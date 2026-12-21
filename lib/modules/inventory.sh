#!/bin/bash
# MINI POS — Inventory business logic.
# FEFO physical allocation (earliest expiry first); cost is derived per receipt batch.
# products.stock and products.average_cost are aggregate/cache fields only.
[[ "${_MINI_POS_INVENTORY_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_INVENTORY_LOADED=1

INVENTORY_MAX_SAFE_MONEY=9007199254740991
INVENTORY_MAX_STOCK=4294967295
inventory__error() { printf 'inventory: %s\n' "$1" >&2; }
inventory__uint() { validate_uint "${1-}" "${2:-9007199254740991}"; }
inventory__rows_json() { [[ -n "${1-}" ]] && jq -cs '.' <<< "$1" || printf '[]'; }
inventory__notes_sql() {
    if [[ -n "${1-}" ]]; then local v; v="$(db_escape "$1")" || return 1; printf "'%s'" "$v"; else printf 'NULL'; fi
}
inventory__validate_context() {
    local actor product
    actor="$(inventory__uint "${1-}" 18446744073709551615)" || { inventory__error 'ID Admin tidak valid.'; return 1; }
    product="$(inventory__uint "${2-}" 18446744073709551615)" || { inventory__error 'ID barang tidak valid.'; return 1; }
    [[ "$actor" != 0 && "$product" != 0 ]] || { inventory__error 'ID Admin dan barang harus lebih besar dari nol.'; return 1; }
    INVENTORY_ACTOR_ID="$actor" INVENTORY_PRODUCT_ID="$product"
}
inventory__get_product() {
    local r
    r="$(db_query "SELECT CONCAT(is_active,'|',stock,'|',COALESCE(CAST(average_cost AS CHAR),'NULL')) FROM products WHERE id=${1} LIMIT 1;")" || return 2
    [[ -n "$r" ]] || return 3
    IFS='|' read -r INVENTORY_ACTIVE INVENTORY_STOCK INVENTORY_AVG <<< "$r"
    [[ "$INVENTORY_ACTIVE" =~ ^[01]$ && "$INVENTORY_STOCK" =~ ^[0-9]+$ ]] || return 2
}
inventory__batch_balance() {
    local balance
    balance="$(db_query "SELECT COALESCE(SUM(quantity_remaining),0) FROM inventory_batches WHERE product_id=${1} AND quantity_remaining>0 AND (expires_on IS NULL OR expires_on>=CURDATE());")" || return 2
    [[ "$balance" =~ ^[0-9]+$ ]] || return 2
    printf '%s' "$balance"
}
inventory__validate_notes() {
    local n="${1-}"
    [[ ! "$n" =~ [[:cntrl:]] && ${#n} -le 255 ]] || { inventory__error 'Catatan maksimal 255 karakter dan tidak boleh berisi karakter kontrol.'; return 1; }
}

# Stok IN: satu input = satu batch, HPP agregat dihitung dari seluruh batch tersisa.
# inventory_add USER_ID PRODUCT_ID QTY UNIT_COST EXPIRY_DAYS NOTES IN|ADJUSTMENT SUPPLIER_ID
inventory_add() {
    (( $# == 8 )) || { inventory__error 'inventory_add <admin_id> <product_id> <jumlah> <modal_per_unit> <hari_expired> <catatan> <IN|ADJUSTMENT> <supplier_id|0>'; return 1; }
    local qty cost days notes notes_sql sql result state_rc movement_type supplier_id supplier_sql supplier_active
    inventory__validate_context "$1" "$2" || return 1
    qty="$(inventory__uint "$3" "$INVENTORY_MAX_STOCK")" || { inventory__error 'Jumlah harus bilangan bulat positif.'; return 1; }
    cost="$(inventory__uint "$4" "$INVENTORY_MAX_SAFE_MONEY")" || { inventory__error 'Modal per unit harus Rupiah bulat positif.'; return 1; }
    [[ "$qty" != 0 && "$cost" != 0 ]] || { inventory__error 'Jumlah dan modal per unit harus lebih besar dari nol.'; return 1; }
    days="$5"; notes="$6"; movement_type="$7"; supplier_id="$8"
    case "$movement_type" in IN|ADJUSTMENT) ;; *) inventory__error 'movement_type tidak valid.'; return 1 ;; esac
    supplier_id="$(inventory__uint "$supplier_id" 18446744073709551615)" || { inventory__error 'ID supplier tidak valid.'; return 1; }
    if [[ "$movement_type" == IN ]]; then
        (( supplier_id > 0 )) || { inventory__error 'Supplier wajib dipilih untuk stok masuk (IN).'; return 1; }
        supplier_active="$(db_query "SELECT COUNT(*) FROM suppliers WHERE id=${supplier_id} AND is_active=1;")" || { inventory__error 'gagal memeriksa supplier.'; return 2; }
        [[ "$supplier_active" == 1 ]] || { inventory__error 'Supplier tidak ditemukan atau sedang nonaktif.'; return 3; }
        supplier_sql="$supplier_id"
    else
        supplier_sql='NULL'
    fi
    days="$(inventory__uint "$days" 36500)" || { inventory__error 'Masa berlaku harus 0–36500 hari (0 = tidak kedaluwarsa).'; return 1; }
    inventory__validate_notes "$notes" || return 1
    (( qty <= INVENTORY_MAX_SAFE_MONEY / cost )) || { inventory__error 'Total modal batch melewati batas nominal aman.'; return 1; }
    inventory_expire_due "$INVENTORY_ACTOR_ID" >/dev/null || { inventory__error 'gagal memproses batch expired sebelum stok masuk.'; return 2; }
    inventory__get_product "$INVENTORY_PRODUCT_ID" || { state_rc=$?; (( state_rc == 3 )) && inventory__error 'Barang tidak ditemukan.' || inventory__error 'Gagal membaca barang.'; return 2; }
    [[ "$INVENTORY_ACTIVE" == 1 ]] || { inventory__error 'Barang nonaktif tidak dapat menerima stok.'; return 3; }
    local batch_balance
    batch_balance="$(inventory__batch_balance "$INVENTORY_PRODUCT_ID")" || { inventory__error 'gagal membaca total batch.'; return 2; }
    if (( batch_balance != INVENTORY_STOCK )); then
        inventory__error "Saldo produk (${INVENTORY_STOCK}) tidak sama dengan batch aktif (${batch_balance}). Rekonsiliasi/valuasi saldo awal terlebih dahulu; stok tidak diubah."; return 3
    fi
    notes_sql="$(inventory__notes_sql "$notes")" || return 2
    local expiry_expr='NULL'
    (( days == 0 )) || expiry_expr="DATE_ADD(CURDATE(), INTERVAL ${days} DAY)"
    sql="/* inventory_add_batch */
UPDATE products p
SET average_cost=ROUND(((SELECT COALESCE(SUM(b.quantity_remaining*b.unit_cost),0)
                          FROM inventory_batches b
                          WHERE b.product_id=p.id AND b.quantity_remaining>0
                            AND (b.expires_on IS NULL OR b.expires_on>=CURDATE())) + (${qty}*${cost})) /
                        (COALESCE((SELECT SUM(b.quantity_remaining) FROM inventory_batches b
                          WHERE b.product_id=p.id AND b.quantity_remaining>0
                            AND (b.expires_on IS NULL OR b.expires_on>=CURDATE())),0)+${qty}),6),
    stock=stock+${qty}
WHERE p.id=${INVENTORY_PRODUCT_ID} AND p.is_active=1 AND p.stock<=(${INVENTORY_MAX_STOCK}-${qty})
  AND (p.stock=0 OR p.average_cost IS NOT NULL)
  AND (${supplier_sql} IS NULL OR EXISTS(SELECT 1 FROM suppliers s WHERE s.id=${supplier_id} AND s.is_active=1));
SET @mp_updated=ROW_COUNT();
INSERT INTO inventory_batches(batch_code,product_id,received_by,supplier_id,quantity_received,quantity_remaining,unit_cost,expires_on,notes)
SELECT CONCAT('TMP-BATCH-',REPLACE(UUID(),'-','')),${INVENTORY_PRODUCT_ID},${INVENTORY_ACTOR_ID},${supplier_sql},${qty},${qty},${cost},${expiry_expr},${notes_sql} WHERE @mp_updated=1;
SET @mp_batch_id=IF(@mp_updated=1,LAST_INSERT_ID(),NULL);
UPDATE inventory_batches SET batch_code=CONCAT('BATCH-',
 CASE WHEN CHAR_LENGTH(CAST(id AS CHAR))<4 THEN LPAD(CAST(id AS CHAR),4,'0') ELSE CAST(id AS CHAR) END,'-',
 RIGHT(CONCAT('000',CAST(product_id AS CHAR)),3),'-',
 CASE WHEN supplier_id IS NULL THEN '000' ELSE RIGHT(CONCAT('000',CAST(supplier_id AS CHAR)),3) END,'-',
 DATE_FORMAT(received_at,'%y%m%d')) WHERE id=@mp_batch_id;
INSERT INTO stock_movements(product_id,user_id,transaction_id,movement_type,quantity,unit_cost_snapshot,cost_total,stock_before,stock_after,notes)
SELECT p.id,${INVENTORY_ACTOR_ID},NULL,'${movement_type}',${qty},${cost},ROUND(${cost}*${qty},0),p.stock-${qty},p.stock,${notes_sql}
FROM products p WHERE p.id=${INVENTORY_PRODUCT_ID} AND @mp_updated=1;
SET @mp_movement_id=LAST_INSERT_ID();
INSERT INTO stock_movement_batch_details(movement_id,batch_id,quantity,unit_cost_snapshot,cost_total)
SELECT @mp_movement_id,@mp_batch_id,${qty},${cost},ROUND(${cost}*${qty},0) WHERE @mp_updated=1;
SELECT JSON_OBJECT('ok',TRUE,'batch_id',@mp_batch_id,'batch_code',(SELECT batch_code FROM inventory_batches WHERE id=@mp_batch_id),'expires_on',(SELECT expires_on FROM inventory_batches WHERE id=@mp_batch_id),
 'product',(SELECT JSON_OBJECT('id',id,'product_code',product_code,'name',name,'stock',stock,'average_cost',CAST(average_cost AS CHAR),
 'stock_value',CAST(ROUND((SELECT COALESCE(SUM(quantity_remaining*unit_cost),0) FROM inventory_batches WHERE product_id=id),0) AS CHAR)) FROM products WHERE id=${INVENTORY_PRODUCT_ID}),
 'supplier',(SELECT JSON_OBJECT('id',s.id,'supplier_code',s.supplier_code,'name',s.name) FROM suppliers s WHERE s.id=${supplier_id} AND ${supplier_sql} IS NOT NULL),'movement',(SELECT JSON_OBJECT('id',id,'movement_type',movement_type,'quantity',quantity,'stock_before',stock_before,'stock_after',stock_after,'unit_cost_snapshot',CAST(unit_cost_snapshot AS CHAR),'cost_total',cost_total,'notes',notes) FROM stock_movements WHERE id=@mp_movement_id)) WHERE @mp_updated=1;"
    if result="$(db_transaction "$sql")" && [[ -n "$result" ]]; then printf '%s\n' "$result"; return 0; fi
    inventory__error 'Pencatatan batch gagal. Periksa pesan MySQL di atas; transaksi dibatalkan tanpa mengubah saldo stok.'; return 2
}

# FEFO allocation helper: consumes batches with the nearest expiry first.
# inventory__take USER PRODUCT QTY OUT|ADJUSTMENT NOTES
inventory__take() {
    local actor="$1" product="$2" qty="$3" movement_type="$4" notes="$5" notes_sql sql result
    notes_sql="$(inventory__notes_sql "$notes")" || return 2
    sql="/* inventory_fefo_take */
UPDATE products SET updated_at=updated_at WHERE id=${product} AND is_active=1;
SET @mp_product_locked=ROW_COUNT();
CREATE TEMPORARY TABLE _mp_fifo_alloc ENGINE=InnoDB AS
SELECT b.id AS batch_id,b.unit_cost,b.quantity_remaining,
 LEAST(b.quantity_remaining,GREATEST(0,${qty}-COALESCE(SUM(b.quantity_remaining) OVER (
   ORDER BY (b.expires_on IS NULL),b.expires_on,b.received_at,b.id
   ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),0))) AS allocated
FROM inventory_batches b
WHERE b.product_id=${product} AND b.quantity_remaining>0 AND (b.expires_on IS NULL OR b.expires_on>=CURDATE());
SET @mp_alloc_qty=COALESCE((SELECT SUM(allocated) FROM _mp_fifo_alloc),0);
SET @mp_balance_ok=(SELECT IF(p.stock=COALESCE((SELECT SUM(b.quantity_remaining) FROM inventory_batches b
  WHERE b.product_id=p.id AND b.quantity_remaining>0 AND (b.expires_on IS NULL OR b.expires_on>=CURDATE())),0),1,0)
  FROM products p WHERE p.id=${product});
SET @mp_alloc_cost=COALESCE((SELECT SUM(ROUND(unit_cost*allocated,0)) FROM _mp_fifo_alloc),0);
SET @mp_avg_cost=IF(${qty}>0,ROUND(@mp_alloc_cost/${qty},6),0);
SET @mp_cost_total=ROUND(@mp_avg_cost*${qty},0);
UPDATE products SET stock=stock-${qty}
WHERE id=${product} AND is_active=1 AND stock>=${qty} AND @mp_alloc_qty=${qty} AND @mp_balance_ok=1;
SET @mp_updated=ROW_COUNT();
UPDATE inventory_batches b INNER JOIN _mp_fifo_alloc a ON a.batch_id=b.id
SET b.quantity_remaining=b.quantity_remaining-a.allocated
WHERE @mp_updated=1 AND a.allocated>0;
UPDATE products p SET p.average_cost=CASE WHEN p.stock=0 THEN NULL ELSE
 (SELECT ROUND(SUM(x.quantity_remaining*x.unit_cost)/NULLIF(SUM(x.quantity_remaining),0),6)
  FROM inventory_batches x WHERE x.product_id=p.id AND x.quantity_remaining>0 AND (x.expires_on IS NULL OR x.expires_on>=CURDATE())) END
WHERE p.id=${product} AND @mp_updated=1;
INSERT INTO stock_movements(product_id,user_id,transaction_id,movement_type,quantity,unit_cost_snapshot,cost_total,stock_before,stock_after,notes)
SELECT p.id,${actor},NULL,'${movement_type}',${qty},@mp_avg_cost,@mp_cost_total,p.stock+${qty},p.stock,${notes_sql}
FROM products p WHERE p.id=${product} AND @mp_updated=1;
SET @mp_movement_id=LAST_INSERT_ID();
INSERT INTO stock_movement_batch_details(movement_id,batch_id,quantity,unit_cost_snapshot,cost_total)
SELECT @mp_movement_id,a.batch_id,a.allocated,a.unit_cost,ROUND(a.allocated*a.unit_cost,0)
FROM _mp_fifo_alloc a WHERE @mp_updated=1 AND a.allocated>0;
DROP TEMPORARY TABLE _mp_fifo_alloc;
SELECT JSON_OBJECT('ok',IF(@mp_updated=1,TRUE,FALSE),'balance_ok',IF(@mp_balance_ok=1,TRUE,FALSE),'product',(SELECT JSON_OBJECT('id',id,'product_code',product_code,'name',name,'stock',stock,'average_cost',IF(average_cost IS NULL,NULL,CAST(average_cost AS CHAR))) FROM products WHERE id=${product}),
 'movement',(SELECT JSON_OBJECT('id',id,'movement_type',movement_type,'quantity',quantity,'unit_cost_snapshot',CAST(unit_cost_snapshot AS CHAR),'cost_total',cost_total,'stock_before',stock_before,'stock_after',stock_after,'notes',notes) FROM stock_movements WHERE id=@mp_movement_id)) WHERE @mp_updated=1;"
    if result="$(db_transaction "$sql")" && [[ -n "$result" ]]; then
        if jq -e '.ok == true' >/dev/null 2>&1 <<< "$result"; then
            printf '%s\n' "$result"
            return 0
        fi
        if [[ "$(jq -r '.balance_ok // false' <<< "$result" 2>/dev/null || printf false)" != true ]]; then
            inventory__error 'Jumlah stok produk tidak sama dengan saldo batch. Rekonsiliasi diperlukan; tidak ada stok yang dikeluarkan.'
        else
            inventory__error 'Batch tidak mencukupi atau barang tidak aktif. Tidak ada stok yang dikeluarkan.'
        fi
        return 3
    fi
    inventory__error 'Stok keluar gagal di database. Periksa pesan SQL; perubahan dibatalkan.'; return 2
}

inventory_issue() {
    (( $# >= 3 && $# <= 4 )) || { inventory__error 'inventory_issue <admin_id> <product_id> <jumlah> [catatan]'; return 1; }
    local qty notes state_rc
    inventory__validate_context "$1" "$2" || return 1
    qty="$(inventory__uint "$3" "$INVENTORY_MAX_STOCK")" || { inventory__error 'Jumlah tidak valid.'; return 1; }
    [[ "$qty" != 0 ]] || { inventory__error 'Jumlah harus lebih besar dari nol.'; return 1; }
    notes="${4-}"; inventory__validate_notes "$notes" || return 1
    inventory_expire_due "$INVENTORY_ACTOR_ID" >/dev/null || { inventory__error 'gagal memproses batch expired sebelum stok keluar.'; return 2; }
    inventory__get_product "$INVENTORY_PRODUCT_ID" || { state_rc=$?; (( state_rc == 3 )) && inventory__error 'Barang tidak ditemukan.' || inventory__error 'Gagal membaca barang.'; return 2; }
    [[ "$INVENTORY_ACTIVE" == 1 ]] || { inventory__error 'Barang nonaktif.'; return 3; }
    (( qty <= INVENTORY_STOCK )) || { inventory__error "Stok tersedia hanya ${INVENTORY_STOCK} unit."; return 3; }
    [[ "$INVENTORY_AVG" != NULL ]] || { inventory__error 'HPP belum tersedia; valuasi batch terlebih dahulu.'; return 3; }
    inventory__take "$INVENTORY_ACTOR_ID" "$INVENTORY_PRODUCT_ID" "$qty" OUT "$notes"
}

# Adjustment increase requires an explicit purchase/value basis and expiry duration.
# inventory_adjust USER PRODUCT TARGET [UNIT_COST] [EXPIRY_DAYS] NOTES
inventory_adjust() {
    (( $# == 4 || $# == 6 )) || { inventory__error 'inventory_adjust <admin_id> <product_id> <stok_target> [modal_per_unit hari_expired] <alasan>'; return 1; }
    local target state_rc old delta cost days notes result
    inventory__validate_context "$1" "$2" || return 1
    target="$(inventory__uint "$3" "$INVENTORY_MAX_STOCK")" || { inventory__error 'Target stok tidak valid.'; return 1; }
    inventory__get_product "$INVENTORY_PRODUCT_ID" || { state_rc=$?; (( state_rc == 3 )) && inventory__error 'Barang tidak ditemukan.' || inventory__error 'Gagal membaca barang.'; return 2; }
    [[ "$INVENTORY_ACTIVE" == 1 ]] || { inventory__error 'Barang nonaktif.'; return 3; }
    old="$INVENTORY_STOCK"
    if (( $# == 4 )); then cost=''; days=365; notes="$4"; else cost="$4"; days="$5"; notes="$6"; fi
    inventory__validate_notes "$notes" || return 1
    inventory_expire_due "$INVENTORY_ACTOR_ID" >/dev/null || { inventory__error 'gagal memproses batch expired sebelum penyesuaian stok.'; return 2; }
    inventory__get_product "$INVENTORY_PRODUCT_ID" || { inventory__error 'gagal membaca stok setelah pembersihan expired.'; return 2; }
    old="$INVENTORY_STOCK"
    (( target == old )) && { jq -cn --argjson stock "$old" '{changed:false,product:{stock:$stock},movement:null}'; return 0; }
    if (( target < old )); then
        delta=$((old-target))
        [[ "$INVENTORY_AVG" != NULL ]] || { inventory__error 'HPP belum tersedia untuk pengurangan stok.'; return 3; }
        inventory__take "$INVENTORY_ACTOR_ID" "$INVENTORY_PRODUCT_ID" "$delta" ADJUSTMENT "$notes"
        return $?
    fi
    [[ -n "$cost" ]] || { inventory__error 'Penyesuaian naik perlu modal per unit agar nilai persediaan tidak ditebak.'; return 1; }
    cost="$(inventory__uint "$cost" "$INVENTORY_MAX_SAFE_MONEY")" || { inventory__error 'Modal per unit tidak valid.'; return 1; }
    days="$(inventory__uint "$days" 36500)" || { inventory__error 'Hari expired harus 0–36500.'; return 1; }
    (( cost > 0 )) || { inventory__error 'Modal per unit harus lebih besar dari nol.'; return 1; }
    delta=$((target-old))
    inventory_add "$INVENTORY_ACTOR_ID" "$INVENTORY_PRODUCT_ID" "$delta" "$cost" "$days" "Stock opname: $notes" ADJUSTMENT 0
}

# Give pre-v2 aggregate stock an opening batch and cost without adding units twice.
# inventory_opening_valuation USER_ID PRODUCT_ID UNIT_COST EXPIRY_DAYS NOTES
inventory_opening_valuation() {
    (( $# == 5 )) || { inventory__error 'inventory_opening_valuation <admin_id> <product_id> <modal_per_unit> <hari_expired> <catatan>'; return 1; }
    local cost days notes notes_sql sql result state_rc
    inventory__validate_context "$1" "$2" || return 1
    cost="$(inventory__uint "$3" "$INVENTORY_MAX_SAFE_MONEY")" || { inventory__error 'Modal per unit tidak valid.'; return 1; }
    days="$(inventory__uint "$4" 36500)" || { inventory__error 'Hari expired harus 0–36500.'; return 1; }
    (( cost > 0 )) || { inventory__error 'Modal per unit harus lebih besar dari nol.'; return 1; }
    notes="$5"; inventory__validate_notes "$notes" || return 1
    inventory_expire_due "$INVENTORY_ACTOR_ID" >/dev/null || return 2
    inventory__get_product "$INVENTORY_PRODUCT_ID" || { state_rc=$?; ((state_rc==3)) && inventory__error 'Barang tidak ditemukan.' || inventory__error 'Gagal membaca barang.'; return 2; }
    [[ "$INVENTORY_ACTIVE" == 1 ]] || { inventory__error 'Barang nonaktif tidak dapat divaluasi.'; return 3; }
    (( INVENTORY_STOCK > 0 )) || { inventory__error 'Saldo stok barang adalah nol; gunakan Stok Masuk (IN), bukan valuasi saldo awal.'; return 3; }
    (( INVENTORY_STOCK <= INVENTORY_MAX_SAFE_MONEY / cost )) || { inventory__error 'Total modal saldo awal melewati batas nominal aman.'; return 1; }
    local batch_balance
    batch_balance="$(inventory__batch_balance "$INVENTORY_PRODUCT_ID")" || return 2
    (( batch_balance == 0 )) || { inventory__error 'Barang sudah memiliki batch; gunakan prosedur rekonsiliasi khusus, bukan valuasi saldo awal.'; return 3; }
    notes_sql="$(inventory__notes_sql "Saldo awal: $notes")" || return 2
    local expiry_expr='NULL'; (( days == 0 )) || expiry_expr="DATE_ADD(CURDATE(),INTERVAL ${days} DAY)"
    sql="/* inventory_opening_valuation */
UPDATE products SET average_cost=${cost} WHERE id=${INVENTORY_PRODUCT_ID} AND is_active=1 AND stock=${INVENTORY_STOCK}
 AND NOT EXISTS(SELECT 1 FROM inventory_batches WHERE product_id=${INVENTORY_PRODUCT_ID} AND quantity_remaining>0);
SET @mp_opening_ok=ROW_COUNT();
INSERT INTO inventory_batches(batch_code,product_id,received_by,supplier_id,quantity_received,quantity_remaining,unit_cost,expires_on,notes)
SELECT CONCAT('TMP-BATCH-',REPLACE(UUID(),'-','')),${INVENTORY_PRODUCT_ID},${INVENTORY_ACTOR_ID},NULL,${INVENTORY_STOCK},${INVENTORY_STOCK},${cost},${expiry_expr},${notes_sql} WHERE @mp_opening_ok=1;
SET @mp_opening_batch=IF(@mp_opening_ok=1,LAST_INSERT_ID(),NULL);
UPDATE inventory_batches SET batch_code=CONCAT('BATCH-',
 CASE WHEN CHAR_LENGTH(CAST(id AS CHAR))<4 THEN LPAD(CAST(id AS CHAR),4,'0') ELSE CAST(id AS CHAR) END,'-',
 RIGHT(CONCAT('000',CAST(product_id AS CHAR)),3),'-000-',DATE_FORMAT(received_at,'%y%m%d')) WHERE id=@mp_opening_batch;
INSERT INTO stock_movements(product_id,user_id,transaction_id,movement_type,quantity,unit_cost_snapshot,cost_total,stock_before,stock_after,notes)
SELECT ${INVENTORY_PRODUCT_ID},${INVENTORY_ACTOR_ID},NULL,'ADJUSTMENT',${INVENTORY_STOCK},${cost},ROUND(${INVENTORY_STOCK}*${cost},0),0,${INVENTORY_STOCK},${notes_sql} WHERE @mp_opening_ok=1;
SET @mp_opening_movement=LAST_INSERT_ID();
INSERT INTO stock_movement_batch_details(movement_id,batch_id,quantity,unit_cost_snapshot,cost_total)
SELECT @mp_opening_movement,@mp_opening_batch,${INVENTORY_STOCK},${cost},ROUND(${INVENTORY_STOCK}*${cost},0) WHERE @mp_opening_ok=1;
SELECT JSON_OBJECT('ok',TRUE,'batch_id',@mp_opening_batch,'batch_code',(SELECT batch_code FROM inventory_batches WHERE id=@mp_opening_batch),'product',(SELECT JSON_OBJECT('id',id,'product_code',product_code,'name',name,'stock',stock,'average_cost',CAST(average_cost AS CHAR)) FROM products WHERE id=${INVENTORY_PRODUCT_ID})) WHERE @mp_opening_ok=1;"
    if result="$(db_transaction "$sql")" && [[ -n "$result" ]]; then printf '%s\n' "$result"; return 0; fi
    inventory__error 'Valuasi saldo awal gagal atau barang sudah divaluasi. Tidak ada stok yang ditambahkan.'; return 3
}

# Expired means expires_on < today: the goods are still valid throughout the stated date.
inventory_expire_product() {
    (( $# == 2 )) || return 1
    local actor product sql result
    actor="$(inventory__uint "$1" 18446744073709551615)" || return 1
    product="$(inventory__uint "$2" 18446744073709551615)" || return 1
    sql="/* inventory_expire_due */
UPDATE products SET updated_at=updated_at WHERE id=${product};
CREATE TEMPORARY TABLE _mp_expired AS
SELECT id AS batch_id,quantity_remaining,unit_cost FROM inventory_batches
WHERE product_id=${product} AND quantity_remaining>0 AND expires_on<CURDATE();
SET @mp_exp_qty=COALESCE((SELECT SUM(quantity_remaining) FROM _mp_expired),0);
SET @mp_exp_cost=COALESCE((SELECT SUM(ROUND(quantity_remaining*unit_cost,0)) FROM _mp_expired),0);
SET @mp_batch_total=COALESCE((SELECT SUM(quantity_remaining) FROM inventory_batches WHERE product_id=${product} AND quantity_remaining>0),0);
-- Reconcile the aggregate product balance against every live batch before expiry.
UPDATE products SET stock=stock-@mp_exp_qty WHERE id=${product} AND stock=@mp_batch_total AND stock>=@mp_exp_qty AND @mp_exp_qty>0;
SET @mp_exp_ok=ROW_COUNT();
INSERT INTO stock_movements(product_id,user_id,transaction_id,movement_type,quantity,unit_cost_snapshot,cost_total,stock_before,stock_after,notes)
SELECT p.id,${actor},NULL,'EXPIRED',@mp_exp_qty,ROUND(@mp_exp_cost/NULLIF(@mp_exp_qty,0),6),ROUND(ROUND(@mp_exp_cost/NULLIF(@mp_exp_qty,0),6)*@mp_exp_qty,0),p.stock+@mp_exp_qty,p.stock,'Penghapusan otomatis batch kedaluwarsa'
FROM products p WHERE p.id=${product} AND @mp_exp_ok=1;
SET @mp_exp_movement=LAST_INSERT_ID();
INSERT INTO stock_movement_batch_details(movement_id,batch_id,quantity,unit_cost_snapshot,cost_total)
SELECT @mp_exp_movement,batch_id,quantity_remaining,unit_cost,ROUND(quantity_remaining*unit_cost,0)
FROM _mp_expired WHERE @mp_exp_ok=1 AND quantity_remaining>0;
UPDATE inventory_batches b INNER JOIN _mp_expired e ON e.batch_id=b.id SET b.quantity_remaining=0 WHERE @mp_exp_ok=1;
UPDATE products p SET p.average_cost=CASE WHEN p.stock=0 THEN NULL ELSE
 (SELECT ROUND(SUM(x.quantity_remaining*x.unit_cost)/NULLIF(SUM(x.quantity_remaining),0),6) FROM inventory_batches x
  WHERE x.product_id=p.id AND x.quantity_remaining>0 AND (x.expires_on IS NULL OR x.expires_on>=CURDATE())) END
WHERE p.id=${product} AND @mp_exp_ok=1;
DROP TEMPORARY TABLE _mp_expired;
SELECT JSON_OBJECT('ok',IF(@mp_exp_qty=0 OR @mp_exp_ok=1,TRUE,FALSE),'expired_quantity',@mp_exp_qty,'movement_id',@mp_exp_movement) AS result;"
    result="$(db_transaction "$sql")" || { inventory__error "gagal memproses batch kedaluwarsa untuk barang ${product}."; return 2; }
    [[ -n "$result" ]] || { inventory__error "server tidak mengembalikan status expired untuk barang ${product}."; return 2; }
    if [[ "$(jq -r '.ok' <<< "$result")" != true ]]; then inventory__error "saldo agregat barang ${product} tidak cocok dengan batch expired; stok tidak diubah."; return 3; fi
    printf '%s\n' "$result"
}
inventory_expire_due() {
    (( $# == 1 )) || { inventory__error 'inventory_expire_due <admin_id>'; return 1; }
    local actor ids id result count=0 failed=0
    actor="$(inventory__uint "$1" 18446744073709551615)" || return 1
    ids="$(db_query 'SELECT DISTINCT product_id FROM inventory_batches WHERE quantity_remaining>0 AND expires_on<CURDATE() ORDER BY product_id;')" || return 2
    while IFS= read -r id; do
        [[ "$id" =~ ^[0-9]+$ ]] || continue
        if result="$(inventory_expire_product "$actor" "$id")"; then
            if [[ -n "$result" && "$(jq -r '.ok' <<< "$result")" == true ]] && (( $(jq -r '.expired_quantity' <<< "$result") > 0 )); then count=$((count + 1)); fi
        else
            failed=1
            inventory__error "batch expired produk ID ${id} belum diproses; perlu rekonsiliasi sebelum transaksi stok."
        fi
    done <<< "$ids"
    (( failed == 0 )) || return 2
    printf '%s' "$count"
}

inventory_list() {
    (( $# <= 2 )) || return 1
    local search="${1-}" low="${2:-0}" search_sql='' low_sql='' escaped rows
    case "$low" in 0) ;; 1) low_sql=' AND p.stock<=p.min_stock' ;; *) inventory__error 'filter low_stock tidak valid.'; return 1 ;; esac
    if [[ -n "$search" ]]; then
        validate_text "$search" 120 || { inventory__error 'pencarian tidak valid.'; return 1; }
        escaped="$(db_escape "$search")" || return 2
        search_sql=" AND (LOCATE('${escaped}',p.product_code)>0 OR LOCATE('${escaped}',p.name)>0)"
    fi
    rows="$(db_query "SELECT JSON_OBJECT('id',p.id,'product_code',p.product_code,'name',p.name,'price',p.price,'stock',p.stock,'min_stock',p.min_stock,
      'is_active',p.is_active,'average_cost',IF(p.average_cost IS NULL,NULL,CAST(p.average_cost AS CHAR)),
      'last_batch_unit_cost',(SELECT CAST(h.unit_cost AS CHAR) FROM inventory_batches h WHERE h.product_id=p.id ORDER BY h.id DESC LIMIT 1),
      'has_batch_history',EXISTS(SELECT 1 FROM inventory_batches hx WHERE hx.product_id=p.id),
      'stock_value',CAST(ROUND(COALESCE((SELECT SUM(b.quantity_remaining*b.unit_cost) FROM inventory_batches b WHERE b.product_id=p.id AND b.quantity_remaining>0),0),0) AS CHAR),
      'next_expiry',(SELECT MIN(b.expires_on) FROM inventory_batches b WHERE b.product_id=p.id AND b.quantity_remaining>0 AND b.expires_on>=CURDATE()),
      'days_to_expiry',(SELECT DATEDIFF(MIN(b.expires_on),CURDATE()) FROM inventory_batches b WHERE b.product_id=p.id AND b.quantity_remaining>0 AND b.expires_on>=CURDATE()),
      'expiring_30d',(SELECT COALESCE(SUM(b.quantity_remaining),0) FROM inventory_batches b WHERE b.product_id=p.id AND b.quantity_remaining>0 AND b.expires_on BETWEEN CURDATE() AND DATE_ADD(CURDATE(),INTERVAL 30 DAY)))
      FROM products p WHERE p.is_active=1${search_sql}${low_sql} ORDER BY p.name,p.id;" )" || { inventory__error 'gagal mengambil daftar stok.'; return 2; }
    inventory__rows_json "$rows"
}

inventory_history() {
    (( $# <= 3 )) || return 1
    local product_id="${1-}" movement="${2:-all}" limit="${3:-50}" psql='' msql='' rows
    if [[ -n "$product_id" ]]; then product_id="$(inventory__uint "$product_id" 18446744073709551615)" || return 1; psql=" AND sm.product_id=${product_id}"; fi
    case "$movement" in all) ;; IN|OUT|ADJUSTMENT|SALE|EXPIRED) msql=" AND sm.movement_type='${movement}'" ;; *) return 1 ;; esac
    limit="$(inventory__uint "$limit" 100)" || return 1; (( limit>=1 )) || return 1
    rows="$(db_query "SELECT JSON_OBJECT('id',sm.id,'product_id',sm.product_id,'product_code',p.product_code,'product_name',p.name,'username',u.username,
      'transaction_id',sm.transaction_id,'invoice_number',(SELECT t.invoice_number FROM transactions t WHERE t.id=sm.transaction_id),'movement_type',sm.movement_type,'quantity',sm.quantity,'unit_cost_snapshot',IF(sm.unit_cost_snapshot IS NULL,NULL,CAST(sm.unit_cost_snapshot AS CHAR)),
      'cost_total',sm.cost_total,'batch_code',(SELECT GROUP_CONCAT(DISTINCT b.batch_code ORDER BY b.batch_code SEPARATOR ', ') FROM stock_movement_batch_details bd JOIN inventory_batches b ON b.id=bd.batch_id WHERE bd.movement_id=sm.id),'stock_before',sm.stock_before,'stock_after',sm.stock_after,'notes',sm.notes,'created_at',sm.created_at,
      'supplier_name',(SELECT GROUP_CONCAT(DISTINCT s.name ORDER BY s.name SEPARATOR ', ') FROM stock_movement_batch_details bd JOIN inventory_batches b ON b.id=bd.batch_id JOIN suppliers s ON s.id=b.supplier_id WHERE bd.movement_id=sm.id AND s.id IS NOT NULL),
      'supplier_code',(SELECT GROUP_CONCAT(DISTINCT s.supplier_code ORDER BY s.supplier_code SEPARATOR ', ') FROM stock_movement_batch_details bd JOIN inventory_batches b ON b.id=bd.batch_id JOIN suppliers s ON s.id=b.supplier_id WHERE bd.movement_id=sm.id AND s.id IS NOT NULL),
      'batches',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('batch_id',bd.batch_id,'batch_code',b.batch_code,'quantity',bd.quantity,'unit_cost',CAST(bd.unit_cost_snapshot AS CHAR),'cost_total',bd.cost_total)) FROM stock_movement_batch_details bd JOIN inventory_batches b ON b.id=bd.batch_id WHERE bd.movement_id=sm.id),JSON_ARRAY()))
      FROM stock_movements sm JOIN products p ON p.id=sm.product_id JOIN users u ON u.id=sm.user_id WHERE 1=1${psql}${msql}
      ORDER BY sm.created_at DESC,sm.id DESC LIMIT ${limit};")" || return 2
    inventory__rows_json "$rows"
}
