#!/bin/bash
# MINI POS — Sales, PPN and product promotions.
# Bash/SQL own all price, tax, promo, FEFO allocation and financial calculations.
[[ "${_MINI_POS_TRANSACTIONS_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_TRANSACTIONS_LOADED=1
TRANSACTION_MAX_SAFE_MONEY=9007199254740991
transaction__error() { printf 'transactions: %s\n' "$1" >&2; }
transaction__uint() { validate_uint "${1-}" "${2:-9007199254740991}"; }
transaction__percent() {
    local v="${1-}"
    [[ "$v" =~ ^([0-9]{1,2})([.][0-9]{1,2})?$|^100([.]0{1,2})?$ ]] || return 1
    awk -v n="$v" 'BEGIN { exit !(n>=0 && n<=100) }' || return 1
    printf '%s' "$v"
}
transaction__valid_days() { local v; v="$(transaction__uint "${1-}" 3650)" || return 1; (( v>=1 )) || return 1; printf '%s' "$v"; }
transaction__make_checkout_token() {
    local token hex
    if [[ -r /proc/sys/kernel/random/uuid ]]; then
        IFS= read -r token < /proc/sys/kernel/random/uuid || token=''
    elif command -v uuidgen >/dev/null 2>&1; then
        token="$(uuidgen)"
    elif command -v openssl >/dev/null 2>&1; then
        hex="$(openssl rand -hex 16)" || return 1
        token="${hex:0:8}-${hex:8:4}-${hex:12:4}-${hex:16:4}-${hex:20:12}"
    else
        token="$(printf '%08x-%04x-%04x-%04x-%04x%08x' "$RANDOM" "$RANDOM" "$RANDOM" "$RANDOM" "$RANDOM" "$RANDOM")"
    fi
    [[ "$token" =~ ^[0-9A-Fa-f-]{36}$ ]] || return 1
    printf '%s' "$token"
}

# Versioned tax setting. Delete means deactivate; historical transaction snapshots remain.
tax_get_current() {
    db_query "SELECT COALESCE((SELECT JSON_OBJECT('id',id,'tax_name',tax_name,'tax_percent',CAST(tax_percent AS CHAR),'is_active',is_active,'created_at',created_at) FROM tax_settings WHERE is_active=1 ORDER BY id DESC LIMIT 1),JSON_OBJECT('id',NULL,'tax_name','PPN','tax_percent','0.00','is_active',FALSE,'created_at',NULL));"
}
tax_set() {
    (( $# == 1 )) || { transaction__error 'tax_set <persentase>'; return 1; }
    local percent result
    percent="$(transaction__percent "$1")" || { transaction__error 'PPN harus angka 0 sampai 100, maksimal 2 desimal.'; return 1; }
    local sql="UPDATE tax_settings SET is_active=0 WHERE is_active=1;
INSERT INTO tax_settings(tax_name,tax_percent,is_active) VALUES('PPN',${percent},1);
SELECT JSON_OBJECT('id',id,'tax_name',tax_name,'tax_percent',CAST(tax_percent AS CHAR),'is_active',is_active,'created_at',created_at) FROM tax_settings WHERE id=LAST_INSERT_ID();"
    result="$(db_transaction "$sql")" || { transaction__error 'gagal menyimpan pengaturan PPN.'; return 2; }
    [[ -n "$result" ]] || return 2; printf '%s\n' "$result"
}
tax_delete() {
    db_transaction "UPDATE tax_settings SET is_active=0 WHERE is_active=1; SELECT JSON_OBJECT('active',FALSE,'tax_percent','0.00');" || { transaction__error 'gagal menonaktifkan PPN.'; return 2; }
}

promo_list() {
    local filter="${1:-all}" where='1=1' rows
    case "$filter" in
      all) ;;
      active) where="pr.is_active=1 AND pr.starts_at<=NOW() AND pr.ends_at>NOW()" ;;
      expired) where="pr.is_active=1 AND pr.ends_at<=NOW()" ;;
      inactive) where="pr.is_active=0" ;;
      *) transaction__error 'filter promo harus all/active/expired/inactive.'; return 1 ;;
    esac
    rows="$(db_query "SELECT JSON_OBJECT('id',pr.id,'product_id',pr.product_id,'product_code',p.product_code,'product_name',p.name,
      'discount_percent',CAST(pr.discount_percent AS CHAR),'starts_at',pr.starts_at,'ends_at',pr.ends_at,'is_active',pr.is_active,
      'status',CASE WHEN pr.is_active=0 THEN 'Dihentikan' WHEN pr.starts_at>NOW() THEN 'Terjadwal' WHEN pr.ends_at<=NOW() THEN 'Tidak berlaku lagi' ELSE 'Aktif' END)
      FROM product_promotions pr JOIN products p ON p.id=pr.product_id WHERE ${where} ORDER BY pr.id DESC;")" || { transaction__error 'gagal memuat promo.'; return 2; }
    [[ -n "$rows" ]] && jq -cs '.' <<< "$rows" || printf '[]'
}

promo_create() {
    (( $# == 3 )) || { transaction__error 'promo_create <product_id> <persentase> <masa_aktif_hari>'; return 1; }
    local id percent days result
    id="$(transaction__uint "$1" 18446744073709551615)" || return 1; [[ "$id" != 0 ]] || return 1
    percent="$(transaction__percent "$2")" || { transaction__error 'Diskon harus 0–100% dengan maksimal 2 desimal.'; return 1; }
    [[ "$percent" != 0 ]] || { transaction__error 'Diskon harus lebih besar dari 0%.'; return 1; }
    days="$(transaction__valid_days "$3")" || { transaction__error 'Masa promo harus 1–3650 hari.'; return 1; }
    result="$(db_transaction "UPDATE product_promotions SET is_active=0 WHERE product_id=${id} AND is_active=1 AND ends_at>NOW();
INSERT INTO product_promotions(product_id,discount_percent,starts_at,ends_at,is_active)
SELECT id,${percent},NOW(),DATE_ADD(NOW(),INTERVAL ${days} DAY),1 FROM products WHERE id=${id} AND is_active=1;
SELECT JSON_OBJECT('id',pr.id,'product_id',pr.product_id,'product_name',p.name,'discount_percent',CAST(pr.discount_percent AS CHAR),'starts_at',pr.starts_at,'ends_at',pr.ends_at,'status','Aktif')
FROM product_promotions pr JOIN products p ON p.id=pr.product_id WHERE pr.id=LAST_INSERT_ID();")" || { transaction__error 'gagal membuat promo. Pastikan barang aktif.'; return 2; }
    [[ -n "$result" ]] || { transaction__error 'barang tidak ditemukan atau nonaktif.'; return 3; }; printf '%s\n' "$result"
}
promo_update() {
    (( $# == 3 )) || { transaction__error 'promo_update <promo_id> <persentase> <masa_aktif_hari>'; return 1; }
    local id percent days
    id="$(transaction__uint "$1" 18446744073709551615)" || return 1
    percent="$(transaction__percent "$2")" || return 1; [[ "$percent" != 0 ]] || return 1
    days="$(transaction__valid_days "$3")" || return 1
    local result
    result="$(db_transaction "UPDATE product_promotions SET discount_percent=${percent},starts_at=NOW(),ends_at=DATE_ADD(NOW(),INTERVAL ${days} DAY),is_active=1 WHERE id=${id};
SELECT JSON_OBJECT('id',id,'product_id',product_id,'discount_percent',CAST(discount_percent AS CHAR),'starts_at',starts_at,'ends_at',ends_at,'is_active',is_active) FROM product_promotions WHERE id=${id};")" || { transaction__error 'gagal mengubah promo.'; return 2; }
    [[ -n "$result" ]] || { transaction__error 'promo tidak ditemukan.'; return 3; }
    printf '%s\n' "$result"
}
promo_delete() {
    (( $# == 1 )) || return 1
    local id; id="$(transaction__uint "$1" 18446744073709551615)" || return 1
    local changed
    changed="$(db_query "UPDATE product_promotions SET is_active=0 WHERE id=${id} AND is_active=1; SELECT ROW_COUNT();")" || { transaction__error 'gagal menghentikan promo.'; return 2; }
    [[ "$changed" == 1 ]] || { transaction__error 'promo tidak ditemukan atau sudah dihentikan.'; return 3; }
    printf '{"id":%s,"is_active":false}\n' "$id"
}

transaction__normalize_cart() {
    local pair id qty; local -A seen=(); TRANSACTION_CART=()
    for pair in "$@"; do
        [[ "$pair" =~ ^([0-9]+):([0-9]+)$ ]] || { transaction__error "format item tidak valid: $pair (gunakan id:jumlah)."; return 1; }
        id="$(transaction__uint "${BASH_REMATCH[1]}" 18446744073709551615)" || return 1
        qty="$(transaction__uint "${BASH_REMATCH[2]}" 4294967295)" || return 1
        [[ "$id" != 0 && "$qty" != 0 ]] || { transaction__error 'ID dan jumlah harus lebih besar dari nol.'; return 1; }
        [[ -z "${seen[$id]+x}" ]] || { transaction__error "Barang ID $id duplikat; gabungkan jumlahnya."; return 1; }
        seen[$id]=1; TRANSACTION_CART+=("${id}:${qty}")
    done
    (( ${#TRANSACTION_CART[@]} > 0 )) || { transaction__error 'Keranjang kosong.'; return 1; }
}
transaction__cart_sql() {
    local pair id qty first=1 sql=''
    for pair in "$@"; do id="${pair%%:*}"; qty="${pair##*:}"; if (( first )); then sql="SELECT ${id} AS product_id,${qty} AS quantity"; first=0; else sql+=" UNION ALL SELECT ${id},${qty}"; fi; done
    printf '%s' "$sql"
}

# Quote returns effective promotional prices, discounts, PPN and FEFO/stock readiness.
transaction_calculate_total() {
    (( $# >= 1 )) || return 1
    local cart_sql result
    transaction__normalize_cart "$@" || return 1
    cart_sql="$(transaction__cart_sql "${TRANSACTION_CART[@]}")"
    result="$(db_query "WITH cart AS (${cart_sql}), priced AS (
      SELECT p.id,p.product_code,p.name,p.price AS original_price,c.quantity,
       pr.id AS promo_id,COALESCE(pr.discount_percent,0) AS promo_percent,
       p.price-ROUND(p.price*COALESCE(pr.discount_percent,0)/100,0) AS final_price,
       COALESCE((SELECT SUM(b.quantity_remaining) FROM inventory_batches b WHERE b.product_id=p.id AND b.quantity_remaining>0 AND (b.expires_on IS NULL OR b.expires_on>=CURDATE())),0) AS available_stock,
       COALESCE((SELECT SUM(b.quantity_remaining) FROM inventory_batches b WHERE b.product_id=p.id AND b.quantity_remaining>0 AND (b.expires_on IS NULL OR b.expires_on>=CURDATE()) AND b.unit_cost IS NOT NULL),0) AS costed_stock,
       (p.stock=COALESCE((SELECT SUM(b.quantity_remaining) FROM inventory_batches b WHERE b.product_id=p.id AND b.quantity_remaining>0 AND (b.expires_on IS NULL OR b.expires_on>=CURDATE())),0)) AS balance_ok
      FROM cart c JOIN products p ON p.id=c.product_id
      LEFT JOIN product_promotions pr ON pr.id=(SELECT x.id FROM product_promotions x WHERE x.product_id=p.id AND x.is_active=1 AND x.starts_at<=NOW() AND x.ends_at>NOW() ORDER BY x.id DESC LIMIT 1)
      WHERE p.is_active=1
    ), totals AS (
      SELECT COUNT(*) item_count,COALESCE(SUM(final_price*quantity),0) subtotal,
       COALESCE(SUM((original_price-final_price)*quantity),0) discount_total,
       COALESCE(SUM(available_stock>=quantity),0) stock_ok,
       COALESCE(SUM(costed_stock>=quantity),0) cost_ok,
       COALESCE(SUM(balance_ok),0) balance_ok,
       COALESCE(SUM(original_price>0),0) priced_ok
      FROM priced
    )
    SELECT JSON_OBJECT('subtotal',totals.subtotal,'discount_total',totals.discount_total,
      'tax_setting_id',(SELECT id FROM tax_settings WHERE is_active=1 ORDER BY id DESC LIMIT 1),
      'tax_percent',COALESCE((SELECT tax_percent FROM tax_settings WHERE is_active=1 ORDER BY id DESC LIMIT 1),0),
      'tax_amount',ROUND(totals.subtotal*COALESCE((SELECT tax_percent FROM tax_settings WHERE is_active=1 ORDER BY id DESC LIMIT 1),0)/100,0),
      'total',totals.subtotal+ROUND(totals.subtotal*COALESCE((SELECT tax_percent FROM tax_settings WHERE is_active=1 ORDER BY id DESC LIMIT 1),0)/100,0),
      'items_found',totals.item_count,'items_requested',${#TRANSACTION_CART[@]},'items_priced',totals.priced_ok,
      'items_in_stock',totals.stock_ok,'items_costed',totals.cost_ok,'items_balance_ok',totals.balance_ok,
      'is_ready',(totals.item_count=${#TRANSACTION_CART[@]} AND totals.priced_ok=${#TRANSACTION_CART[@]} AND totals.stock_ok=${#TRANSACTION_CART[@]} AND totals.cost_ok=${#TRANSACTION_CART[@]} AND totals.balance_ok=${#TRANSACTION_CART[@]} AND totals.subtotal+ROUND(totals.subtotal*COALESCE((SELECT tax_percent FROM tax_settings WHERE is_active=1 ORDER BY id DESC LIMIT 1),0)/100,0)<=${TRANSACTION_MAX_SAFE_MONEY}),
      'items',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('product_id',id,'product_code',product_code,'name',name,'quantity',quantity,'original_price',original_price,'promo_id',promo_id,'promo_percent',promo_percent,'final_price',final_price,'discount_total',(original_price-final_price)*quantity,'subtotal',final_price*quantity,'available_stock',available_stock)) FROM priced),JSON_ARRAY()))
    FROM totals;")" || { transaction__error 'gagal menghitung total keranjang.'; return 2; }
    [[ -n "$result" ]] || return 2; printf '%s\n' "$result"
}

transaction_create() {
    (( $# >= 3 )) || { transaction__error 'transaction_create <admin_id> <dibayar> <product_id:jumlah> [...]'; return 1; }
    local actor paid cart_sql quote total ready checkout_token escaped_checkout_token sql result latest_quote latest_ready latest_total
    actor="$(transaction__uint "$1" 18446744073709551615)" || return 1; [[ "$actor" != 0 ]] || return 1
    paid="$(transaction__uint "$2" "$TRANSACTION_MAX_SAFE_MONEY")" || { transaction__error 'Pembayaran harus Rupiah bulat.'; return 1; }
    shift 2; transaction__normalize_cart "$@" || return 1
    if declare -F inventory_expire_due >/dev/null 2>&1; then inventory_expire_due "$actor" >/dev/null || { transaction__error 'gagal memproses batch kedaluwarsa sebelum checkout.'; return 2; }; fi
    cart_sql="$(transaction__cart_sql "${TRANSACTION_CART[@]}")"
    quote="$(transaction_calculate_total "${TRANSACTION_CART[@]}")" || return 2
    ready="$(jq -r '.is_ready' <<< "$quote")"; total="$(jq -r '.total' <<< "$quote")"
    [[ "$ready" == true || "$ready" == 1 ]] || { transaction__error 'Keranjang belum siap: periksa barang, stok batch aktif, expired dan modal batch.'; return 3; }
    total="$(transaction__uint "$total" "$TRANSACTION_MAX_SAFE_MONEY")" || return 3
    (( paid >= total )) || { transaction__error "Pembayaran kurang. Total yang harus dibayar Rp${total}."; return 5; }
    checkout_token="$(transaction__make_checkout_token)" || { transaction__error 'gagal membuat token checkout yang aman.'; return 2; }; escaped_checkout_token="$(db_escape "$checkout_token")"
    sql="/* transaction_create_fefo_ppn_promo */
CREATE TEMPORARY TABLE _mp_cart ENGINE=InnoDB AS ${cart_sql};
-- Lock each master product row before reading its batch allocations.
UPDATE products p JOIN _mp_cart c ON c.product_id=p.id SET p.updated_at=p.updated_at WHERE p.is_active=1;
CREATE TEMPORARY TABLE _mp_fifo ENGINE=InnoDB AS
SELECT b.id batch_id,b.product_id,b.unit_cost,b.quantity_remaining,c.quantity required_quantity,
 LEAST(b.quantity_remaining,GREATEST(0,c.quantity-COALESCE(SUM(b.quantity_remaining) OVER (
  PARTITION BY b.product_id ORDER BY (b.expires_on IS NULL),b.expires_on,b.received_at,b.id
  ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),0))) allocated
FROM inventory_batches b JOIN _mp_cart c ON c.product_id=b.product_id
WHERE b.quantity_remaining>0 AND (b.expires_on IS NULL OR b.expires_on>=CURDATE());
SET @mp_item_count=(SELECT COUNT(*) FROM _mp_cart);
SET @mp_found=(SELECT COUNT(*) FROM products p JOIN _mp_cart c ON c.product_id=p.id WHERE p.is_active=1 AND p.price>0);
SET @mp_alloc_ok=(SELECT COUNT(*) FROM (SELECT c.product_id,c.quantity,COALESCE(SUM(f.allocated),0) allocated FROM _mp_cart c LEFT JOIN _mp_fifo f ON f.product_id=c.product_id GROUP BY c.product_id,c.quantity HAVING allocated=c.quantity) z);
SET @mp_balance_ok=(SELECT COUNT(*) FROM (SELECT c.product_id,p.stock,COALESCE(SUM(b.quantity_remaining),0) batch_stock FROM _mp_cart c JOIN products p ON p.id=c.product_id LEFT JOIN inventory_batches b ON b.product_id=p.id AND b.quantity_remaining>0 AND (b.expires_on IS NULL OR b.expires_on>=CURDATE()) GROUP BY c.product_id,p.stock HAVING p.stock=batch_stock) z);
SET @mp_subtotal=(SELECT COALESCE(SUM((p.price-ROUND(p.price*COALESCE(pr.discount_percent,0)/100,0))*c.quantity),0)
 FROM products p JOIN _mp_cart c ON c.product_id=p.id LEFT JOIN product_promotions pr ON pr.id=(SELECT x.id FROM product_promotions x WHERE x.product_id=p.id AND x.is_active=1 AND x.starts_at<=NOW() AND x.ends_at>NOW() ORDER BY x.id DESC LIMIT 1) WHERE p.is_active=1 AND p.price>0);
SET @mp_discount=(SELECT COALESCE(SUM(ROUND(p.price*COALESCE(pr.discount_percent,0)/100,0)*c.quantity),0)
 FROM products p JOIN _mp_cart c ON c.product_id=p.id LEFT JOIN product_promotions pr ON pr.id=(SELECT x.id FROM product_promotions x WHERE x.product_id=p.id AND x.is_active=1 AND x.starts_at<=NOW() AND x.ends_at>NOW() ORDER BY x.id DESC LIMIT 1) WHERE p.is_active=1 AND p.price>0);
SET @mp_tax_id=(SELECT id FROM tax_settings WHERE is_active=1 ORDER BY id DESC LIMIT 1);
SET @mp_tax_percent=COALESCE((SELECT tax_percent FROM tax_settings WHERE is_active=1 ORDER BY id DESC LIMIT 1),0);
SET @mp_tax=ROUND(@mp_subtotal*@mp_tax_percent/100,0);
SET @mp_total=@mp_subtotal+@mp_tax;
SET @mp_cogs=(SELECT COALESCE(SUM(ROUND(unit_cost*allocated,0)),0) FROM _mp_fifo);
SET @mp_ready=(@mp_found=@mp_item_count AND @mp_alloc_ok=@mp_item_count AND @mp_balance_ok=@mp_item_count AND @mp_subtotal<=${TRANSACTION_MAX_SAFE_MONEY} AND @mp_cogs<=${TRANSACTION_MAX_SAFE_MONEY} AND @mp_total<=${TRANSACTION_MAX_SAFE_MONEY} AND ${paid}>=@mp_total AND EXISTS(SELECT id FROM users WHERE id=${actor} AND is_active=1));
UPDATE inventory_batches b JOIN _mp_fifo f ON f.batch_id=b.id SET b.quantity_remaining=b.quantity_remaining-f.allocated WHERE @mp_ready=1 AND f.allocated>0;
UPDATE products p JOIN _mp_cart c ON c.product_id=p.id SET p.stock=p.stock-c.quantity WHERE @mp_ready=1;
UPDATE products p SET p.average_cost=CASE WHEN p.stock=0 THEN NULL ELSE (SELECT ROUND(SUM(b.quantity_remaining*b.unit_cost)/NULLIF(SUM(b.quantity_remaining),0),6) FROM inventory_batches b WHERE b.product_id=p.id AND b.quantity_remaining>0 AND (b.expires_on IS NULL OR b.expires_on>=CURDATE())) END
WHERE @mp_ready=1 AND p.id IN (SELECT product_id FROM _mp_cart);
INSERT INTO transactions(invoice_number,checkout_token,user_id,subtotal,discount_total,tax_setting_id,tax_percent_snapshot,tax_amount,total,paid,change_amount)
SELECT CONCAT('TMP-INV-',REPLACE(UUID(),'-','')),'${escaped_checkout_token}',${actor},@mp_subtotal,@mp_discount,@mp_tax_id,@mp_tax_percent,@mp_tax,@mp_total,${paid},${paid}-@mp_total WHERE @mp_ready=1;
SET @mp_transaction_id=IF(@mp_ready=1,LAST_INSERT_ID(),NULL);
UPDATE transactions SET invoice_number=CONCAT('INV-',DATE_FORMAT(created_at,'%y%m%d'),'-',
 CASE WHEN CHAR_LENGTH(CAST(id AS CHAR))<4 THEN LPAD(CAST(id AS CHAR),4,'0') ELSE CAST(id AS CHAR) END,'-',LPAD(FLOOR(RAND()*1000),3,'0'))
WHERE id=@mp_transaction_id AND @mp_ready=1;
SET @mp_invoice=(SELECT invoice_number FROM transactions WHERE id=@mp_transaction_id LIMIT 1);
INSERT INTO transaction_details(transaction_id,product_id,product_code_snapshot,product_name_snapshot,unit_price,original_unit_price,promo_id,promo_percent_snapshot,discount_subtotal,unit_cost_snapshot,quantity,subtotal,cost_subtotal)
SELECT @mp_transaction_id,p.id,p.product_code,p.name,
 p.price-ROUND(p.price*COALESCE(pr.discount_percent,0)/100,0),p.price,pr.id,COALESCE(pr.discount_percent,0),
 ROUND(p.price*COALESCE(pr.discount_percent,0)/100,0)*c.quantity,
 ROUND(COALESCE(costs.cost_total,0)/c.quantity,6),c.quantity,
 (p.price-ROUND(p.price*COALESCE(pr.discount_percent,0)/100,0))*c.quantity,
 COALESCE(costs.cost_total,0)
FROM products p JOIN _mp_cart c ON c.product_id=p.id
LEFT JOIN product_promotions pr ON pr.id=(SELECT x.id FROM product_promotions x WHERE x.product_id=p.id AND x.is_active=1 AND x.starts_at<=NOW() AND x.ends_at>NOW() ORDER BY x.id DESC LIMIT 1)
LEFT JOIN (SELECT product_id,SUM(ROUND(unit_cost*allocated,0)) cost_total FROM _mp_fifo GROUP BY product_id) costs ON costs.product_id=p.id
WHERE @mp_ready=1 AND p.is_active=1;
INSERT INTO stock_movements(product_id,user_id,transaction_id,movement_type,quantity,unit_cost_snapshot,cost_total,stock_before,stock_after,notes)
SELECT p.id,${actor},@mp_transaction_id,'SALE',c.quantity,
 ROUND(COALESCE(costs.cost_total,0)/c.quantity,6),COALESCE(costs.cost_total,0),p.stock+c.quantity,p.stock,CONCAT('Penjualan ',@mp_invoice)
FROM products p JOIN _mp_cart c ON c.product_id=p.id
LEFT JOIN (SELECT product_id,SUM(ROUND(unit_cost*allocated,0)) cost_total FROM _mp_fifo GROUP BY product_id) costs ON costs.product_id=p.id
WHERE @mp_ready=1;
INSERT INTO stock_movement_batch_details(movement_id,batch_id,quantity,unit_cost_snapshot,cost_total)
SELECT sm.id,f.batch_id,f.allocated,f.unit_cost,ROUND(f.unit_cost*f.allocated,0)
FROM stock_movements sm JOIN _mp_fifo f ON f.product_id=sm.product_id
WHERE sm.transaction_id=@mp_transaction_id AND sm.movement_type='SALE' AND f.allocated>0;
DROP TEMPORARY TABLE _mp_fifo;
DROP TEMPORARY TABLE _mp_cart;
SELECT JSON_OBJECT('ok',IF(@mp_ready=1,TRUE,FALSE),'id',IF(@mp_ready=1,@mp_transaction_id,NULL),'invoice_number',IF(@mp_ready=1,@mp_invoice,NULL),
 'subtotal',@mp_subtotal,'discount_total',@mp_discount,'tax_percent',@mp_tax_percent,'tax_amount',@mp_tax,'total',@mp_total,'paid',${paid},'change_amount',${paid}-@mp_total,
 'cost_total',@mp_cogs,'batch_balance_ok',IF(@mp_balance_ok=@mp_item_count,TRUE,FALSE),'created_at',NOW()) AS result;"
    # The MySQL client can occasionally return a misleading/non-JSON status
    # after COMMIT. Never trust that status alone: verify the unique invoice in
    # a fresh connection. If it exists, the sale was committed and must not be
    # reported as failed (which could cause the cashier to charge twice).
    local transaction_db_rc=0 verified
    result="$(db_transaction "$sql")" || transaction_db_rc=$?
    verified="$(db_query "SELECT JSON_OBJECT(
      'ok',TRUE,'id',t.id,'invoice_number',t.invoice_number,'subtotal',t.subtotal,
      'discount_total',t.discount_total,'tax_percent',CAST(t.tax_percent_snapshot AS CHAR),
      'tax_amount',t.tax_amount,'total',t.total,'paid',t.paid,'change_amount',t.change_amount,
      'cost_total',(SELECT CASE WHEN COUNT(*)>0 AND COUNT(*)=COUNT(d.cost_subtotal) THEN SUM(d.cost_subtotal) ELSE NULL END FROM transaction_details d WHERE d.transaction_id=t.id),
      'created_at',t.created_at
    ) FROM transactions t WHERE t.checkout_token='${escaped_checkout_token}' LIMIT 1;")" || {
        transaction__error "status checkout belum dapat diverifikasi untuk token ${checkout_token}. Jangan ulangi pembayaran sebelum memeriksa Riwayat Transaksi."; return 4;
    }
    if [[ -z "$verified" ]] || ! jq -e 'type=="object" and (.id != null) and (.invoice_number != null)' >/dev/null 2>&1 <<< "$verified"; then
        if (( transaction_db_rc != 0 )); then
            transaction__error 'Transaksi gagal di database; invoice tidak ditemukan setelah pemeriksaan. Tidak ada transaksi yang terkonfirmasi.'
            return 2
        fi
        # The authoritative transaction SQL re-checks payment after it has
        # recomputed totals. If tax/promo/price changed between the first quote
        # and the atomic write, return a distinct code so the CLI can request
        # another payment amount without confusing this with a stock/HPP error.
        latest_quote="$(transaction_calculate_total "${TRANSACTION_CART[@]}")" || {
            transaction__error 'Transaksi tidak dibuat dan total terbaru tidak dapat diverifikasi.'
            return 3
        }
        latest_ready="$(jq -r '.is_ready' <<< "$latest_quote")"
        latest_total="$(transaction__uint "$(jq -r '.total // 0' <<< "$latest_quote")" "$TRANSACTION_MAX_SAFE_MONEY")" || return 3
        if [[ "$latest_ready" == true || "$latest_ready" == 1 ]] && (( paid < latest_total )); then
            transaction__error "Pembayaran kurang setelah total diperbarui. Total yang harus dibayar Rp${latest_total}."
            return 5
        fi
        transaction__error 'Transaksi tidak dibuat: stok batch berubah/tidak cukup, barang nonaktif, atau HPP tidak tersedia.'
        return 3
    fi
    printf '%s\n' "$verified"
}

transaction_get_detail() {
    (( $# == 1 )) || return 1
    local id result
    id="$(transaction__uint "$1" 18446744073709551615)" || { transaction__error 'ID transaksi tidak valid.'; return 1; }
    [[ "$id" != 0 ]] || return 1
    result="$(db_query "SELECT JSON_OBJECT('id',t.id,'invoice_number',t.invoice_number,'subtotal',t.subtotal,'discount_total',t.discount_total,
      'tax_percent',CAST(t.tax_percent_snapshot AS CHAR),'tax_amount',t.tax_amount,'total',t.total,'paid',t.paid,'change_amount',t.change_amount,
      'cost_total',(SELECT CASE WHEN COUNT(*)>0 AND COUNT(*)=COUNT(d.cost_subtotal) THEN SUM(d.cost_subtotal) ELSE NULL END FROM transaction_details d WHERE d.transaction_id=t.id),
      'cashier',(SELECT u.username FROM users u WHERE u.id=t.user_id),
      'created_at',t.created_at,'items',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('product_id',d.product_id,'product_code',d.product_code_snapshot,'name',d.product_name_snapshot,
      'original_unit_price',d.original_unit_price,'unit_price',d.unit_price,'promo_id',d.promo_id,'promo_percent',CAST(d.promo_percent_snapshot AS CHAR),
      'discount_subtotal',d.discount_subtotal,'quantity',d.quantity,'subtotal',d.subtotal,'cost_subtotal',d.cost_subtotal,
      'batch_allocations',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('batch_id',bd.batch_id,'batch_code',ib.batch_code,'quantity',bd.quantity,'unit_cost',CAST(bd.unit_cost_snapshot AS CHAR),'cost_total',bd.cost_total,'expires_on',ib.expires_on,'received_at',ib.received_at))
        FROM stock_movements sm JOIN stock_movement_batch_details bd ON bd.movement_id=sm.id JOIN inventory_batches ib ON ib.id=bd.batch_id
        WHERE sm.transaction_id=t.id AND sm.product_id=d.product_id AND sm.movement_type='SALE'),JSON_ARRAY()))) FROM transaction_details d WHERE d.transaction_id=t.id),JSON_ARRAY()))
      FROM transactions t WHERE t.id=${id} LIMIT 1;")" || { transaction__error 'gagal mengambil detail transaksi.'; return 2; }
    [[ -n "$result" ]] || { transaction__error 'transaksi tidak ditemukan.'; return 3; }
    printf '%s\n' "$result"
}
