#!/bin/bash
# MINI POS — Inventory API routes (owner: Rafis).
# The central router must enforce session and CSRF before calling POST routes.
[[ "${_MINI_POS_INVENTORY_API_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_INVENTORY_API_LOADED=1

inventory_api__method() {
    local expected="$1"
    [[ "${API_METHOD:-GET}" == "$expected" ]] || {
        api_set_error 405 "Action Inventory harus menggunakan metode ${expected}."
        return 1
    }
}

inventory_api__body_uint() {
    local key="$1" minimum="${2:-0}" maximum="${3:-9007199254740991}" body="${API_JSON-}"
    [[ -n "$body" ]] || body='{}'
    jq -er --arg key "$key" --argjson minimum "$minimum" --argjson maximum "$maximum" '
        .[$key] as $value |
        if ($value | type) == "number" and $value == ($value | floor)
           and $value >= $minimum and $value <= $maximum
        then ($value | tostring)
        else error("field harus berupa integer dalam rentang yang diizinkan") end
    ' <<< "$body" 2>/dev/null
}

inventory_api__body_has_field() {
    local key="$1" body="${API_JSON-}"
    [[ -n "$body" ]] || body='{}'
    jq -e --arg key "$key" 'has($key)' >/dev/null 2>&1 <<< "$body"
}

inventory_api__body_optional_text() {
    local key="$1" body="${API_JSON-}"
    [[ -n "$body" ]] || body='{}'
    jq -er --arg key "$key" '
        if (has($key) | not) or .[$key] == null then ""
        elif (.[$key] | type) == "string" and ((.[$key] | contains("\u0000")) | not) then .[$key]
        else error("field harus berupa string") end
    ' <<< "$body" 2>/dev/null
}


api_route_inventory_list() {
    inventory_api__method GET || return 0
    local search low_stock result rc
    search="$(api_query_param search 2>/dev/null || true)"
    low_stock="$(api_query_param low_stock 2>/dev/null || true)"
    low_stock="${low_stock:-0}"
    if result="$(inventory_list "$search" "$low_stock" 2>&1)"; then
        api_set_success 'Daftar stok berhasil dimuat.' "$result"
    else
        rc=$?
        case "$rc" in
            1) api_set_error 422 'Filter Inventory tidak valid.' ;;
            *) api_set_error 500 'Gagal memuat daftar stok.' ;;
        esac
    fi
}

api_route_inventory_add() {
    inventory_api__method POST || return 0
    local product_id quantity unit_cost expiry_days supplier_id notes result rc
    product_id="$(inventory_api__body_uint product_id 1)" || { api_set_error 422 'product_id wajib berupa integer positif.'; return 0; }
    quantity="$(inventory_api__body_uint quantity 1 4294967295)" || { api_set_error 422 'quantity wajib integer positif sampai 4294967295.'; return 0; }
    unit_cost="$(inventory_api__body_uint unit_cost 1 9007199254740991)" || { api_set_error 422 'unit_cost wajib berupa integer Rupiah positif.'; return 0; }
    supplier_id="$(inventory_api__body_uint supplier_id 1 18446744073709551615)" || { api_set_error 422 'supplier_id wajib dipilih untuk stok masuk.'; return 0; }
    if inventory_api__body_has_field expiry_days; then
        expiry_days="$(inventory_api__body_uint expiry_days 0 36500)" || { api_set_error 422 'expiry_days harus integer 0–36500.'; return 0; }
    else expiry_days=365; fi
    notes="$(inventory_api__body_optional_text notes)" || { api_set_error 422 'notes harus berupa string.'; return 0; }
    if result="$(inventory_add "${SESSION_USER_ID:-}" "$product_id" "$quantity" "$unit_cost" "$expiry_days" "$notes" IN "$supplier_id" 2>&1)"; then
        api_set_success 'Stok masuk berhasil dicatat.' "$result"
    else
        rc=$?
        case "$rc" in
            1) api_set_error 422 'Input stok masuk tidak valid.' ;;
            3) api_set_error 409 "${result#inventory: }" ;;
            *) api_set_error 500 'Stok masuk gagal disimpan. Tidak ada perubahan yang diterapkan.' ;;
        esac
    fi
}

api_route_inventory_issue() {
    inventory_api__method POST || return 0
    local product_id quantity notes result rc
    product_id="$(inventory_api__body_uint product_id 1)" || { api_set_error 422 'product_id wajib berupa integer positif.'; return 0; }
    quantity="$(inventory_api__body_uint quantity 1 4294967295)" || { api_set_error 422 'quantity wajib integer positif sampai 4294967295.'; return 0; }
    notes="$(inventory_api__body_optional_text notes)" || { api_set_error 422 'notes harus berupa string.'; return 0; }
    if result="$(inventory_issue "${SESSION_USER_ID:-}" "$product_id" "$quantity" "$notes" 2>&1)"; then
        api_set_success 'Stok keluar berhasil dicatat.' "$result"
    else
        rc=$?
        case "$rc" in
            1) api_set_error 422 'Input stok keluar tidak valid.' ;;
            3) api_set_error 409 "${result#inventory: }" ;;
            *) api_set_error 500 'Stok keluar gagal disimpan. Tidak ada perubahan yang diterapkan.' ;;
        esac
    fi
}

api_route_inventory_adjust() {
    inventory_api__method POST || return 0
    local product_id new_stock unit_cost expiry_days notes result rc
    product_id="$(inventory_api__body_uint product_id 1)" || { api_set_error 422 'product_id wajib berupa integer positif.'; return 0; }
    new_stock="$(inventory_api__body_uint new_stock 0 4294967295)" || { api_set_error 422 'new_stock wajib integer 0 sampai 4294967295.'; return 0; }
    unit_cost="$(inventory_api__body_uint unit_cost 1 9007199254740991 2>/dev/null || true)"
    if inventory_api__body_has_field expiry_days; then
        expiry_days="$(inventory_api__body_uint expiry_days 0 36500)" || { api_set_error 422 'expiry_days harus integer 0–36500.'; return 0; }
    else expiry_days=365; fi
    notes="$(inventory_api__body_optional_text notes)" || { api_set_error 422 'notes harus berupa string.'; return 0; }
    [[ -n "${notes//[[:space:]]/}" ]] || { api_set_error 422 'notes wajib menjelaskan alasan penyesuaian.'; return 0; }
    if [[ -n "$unit_cost" ]]; then
        if result="$(inventory_adjust "${SESSION_USER_ID:-}" "$product_id" "$new_stock" "$unit_cost" "$expiry_days" "$notes" 2>&1)"; then
            api_set_success 'Penyesuaian stok berhasil diproses.' "$result"; return 0
        else rc=$?; fi
    else
        if result="$(inventory_adjust "${SESSION_USER_ID:-}" "$product_id" "$new_stock" "$notes" 2>&1)"; then
            api_set_success 'Penyesuaian stok berhasil diproses.' "$result"; return 0
        else rc=$?; fi
    fi
    case "$rc" in
        1) api_set_error 422 'Input penyesuaian stok tidak valid.' ;;
        3) api_set_error 409 "${result#inventory: }" ;;
        *) api_set_error 500 "Penyesuaian stok gagal. ${result}" ;;
    esac
}

api_route_inventory_opening_valuation() {
    inventory_api__method POST || return 0
    local product_id unit_cost expiry_days notes result rc
    product_id="$(inventory_api__body_uint product_id 1)" || { api_set_error 422 'product_id wajib integer positif.'; return 0; }
    unit_cost="$(inventory_api__body_uint unit_cost 1 9007199254740991)" || { api_set_error 422 'unit_cost wajib integer Rupiah positif.'; return 0; }
    expiry_days="$(inventory_api__body_uint expiry_days 0 36500)" || expiry_days=365
    notes="$(inventory_api__body_optional_text notes)" || { api_set_error 422 'notes harus berupa string.'; return 0; }
    [[ -n "${notes//[[:space:]]/}" ]] || { api_set_error 422 'Catatan sumber modal wajib diisi.'; return 0; }
    if result="$(inventory_opening_valuation "${SESSION_USER_ID:-}" "$product_id" "$unit_cost" "$expiry_days" "$notes" 2>&1)"; then
        api_set_success 'Saldo stok lama berhasil divaluasi tanpa menambah jumlah unit.' "$result"
    else
        rc=$?
        case "$rc" in 1) api_set_error 422 'Input valuasi saldo awal tidak valid.' ;; 3) api_set_error 409 "${result#inventory: }" ;; *) api_set_error 500 "Valuasi saldo awal gagal. ${result}" ;; esac
    fi
}

api_route_inventory_history() {
    inventory_api__method GET || return 0
    local product_id movement_type limit result rc
    product_id="$(api_query_param product_id 2>/dev/null || true)"
    movement_type="$(api_query_param movement_type 2>/dev/null || true)"
    movement_type="${movement_type:-all}"
    limit="$(api_query_param limit 2>/dev/null || true)"
    limit="${limit:-50}"
    if result="$(inventory_history "$product_id" "$movement_type" "$limit" 2>&1)"; then
        api_set_success 'Riwayat pergerakan stok berhasil dimuat.' "$result"
    else
        rc=$?
        case "$rc" in
            1) api_set_error 422 'Filter riwayat pergerakan stok tidak valid.' ;;
            *) api_set_error 500 'Gagal memuat riwayat pergerakan stok.' ;;
        esac
    fi
}


# Read-only batch directory endpoints for the Web GUI. These endpoints query
# the v6.4 schema directly and deliberately do not add CLI/business-module APIs.
inventory_api__valid_date() {
    local value="${1-}" normalized
    [[ -z "$value" ]] && return 0
    [[ "$value" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || return 1
    normalized="$(date -d "$value" +%F 2>/dev/null)" || return 1
    [[ "$normalized" == "$value" ]]
}

api_route_inventory_batches_list() {
    inventory_api__method GET || return 0
    local supplier_id date_from date_to status search limit
    local supplier_sql='' from_sql='' to_sql='' status_sql='' search_sql='' escaped result

    supplier_id="$(api_query_param supplier_id 2>/dev/null || true)"
    supplier_id="${supplier_id:-all}"
    date_from="$(api_query_param date_from 2>/dev/null || true)"
    date_to="$(api_query_param date_to 2>/dev/null || true)"
    status="$(api_query_param status 2>/dev/null || true)"
    status="${status:-all}"
    search="$(api_query_param search 2>/dev/null || true)"
    limit="$(api_query_param limit 2>/dev/null || true)"
    limit="${limit:-5000}"

    case "$supplier_id" in
        all|'') ;;
        none) supplier_sql=' AND b.supplier_id IS NULL' ;;
        [1-9]* )
            [[ "$supplier_id" =~ ^[1-9][0-9]{0,19}$ ]] || { api_set_error 422 'Filter pemasok tidak valid.'; return 0; }
            supplier_sql=" AND b.supplier_id=${supplier_id}" ;;
        *) api_set_error 422 'Filter pemasok tidak valid.'; return 0 ;;
    esac

    inventory_api__valid_date "$date_from" || { api_set_error 422 'Tanggal awal filter batch tidak valid.'; return 0; }
    inventory_api__valid_date "$date_to" || { api_set_error 422 'Tanggal akhir filter batch tidak valid.'; return 0; }
    if [[ -n "$date_from" && -n "$date_to" && "$date_from" > "$date_to" ]]; then
        api_set_error 422 'Tanggal awal tidak boleh melewati tanggal akhir.'; return 0
    fi
    [[ -z "$date_from" ]] || from_sql=" AND b.received_at >= '${date_from} 00:00:00'"
    [[ -z "$date_to" ]] || to_sql=" AND b.received_at < DATE_ADD('${date_to}', INTERVAL 1 DAY)"

    case "$status" in
        all|'') ;;
        available) status_sql=' AND b.quantity_remaining>0 AND (b.expires_on IS NULL OR b.expires_on>DATE_ADD(CURDATE(),INTERVAL 30 DAY))' ;;
        expiring) status_sql=' AND b.quantity_remaining>0 AND b.expires_on BETWEEN CURDATE() AND DATE_ADD(CURDATE(),INTERVAL 30 DAY)' ;;
        depleted) status_sql=' AND b.quantity_remaining=0 AND (b.expires_on IS NULL OR b.expires_on>=CURDATE())' ;;
        expired) status_sql=' AND b.expires_on IS NOT NULL AND b.expires_on<CURDATE()' ;;
        *) api_set_error 422 'Filter status batch tidak valid.'; return 0 ;;
    esac

    [[ "$limit" =~ ^[0-9]{1,5}$ ]] && (( 10#$limit >= 1 && 10#$limit <= 5000 )) || {
        api_set_error 422 'Batas jumlah batch harus 1 sampai 5000.'; return 0;
    }
    if [[ -n "$search" ]]; then
        (( ${#search} <= 120 )) && [[ ! "$search" =~ [[:cntrl:]] ]] || {
            api_set_error 422 'Pencarian batch maksimal 120 karakter dan tidak boleh berisi karakter kontrol.'; return 0;
        }
        escaped="$(db_escape "$search")" || { api_set_error 500 'Gagal menyiapkan filter pencarian batch.'; return 0; }
        search_sql=" AND LOCATE('${escaped}',CONCAT_WS(' ',b.batch_code,p.product_code,p.name,s.supplier_code,s.name))>0"
    fi

    result="$(db_query "SELECT COALESCE(JSON_ARRAYAGG(JSON_OBJECT(
      'id',q.id,'batch_code',q.batch_code,'product_id',q.product_id,'product_code',q.product_code,'product_name',q.product_name,
      'supplier_id',q.supplier_id,'supplier_code',q.supplier_code,'supplier_name',q.supplier_name,
      'received_by',q.received_by,'username',q.username,'quantity_received',q.quantity_received,'quantity_remaining',q.quantity_remaining,
      'unit_cost',CAST(q.unit_cost AS CHAR),'purchase_value',CAST(ROUND(q.quantity_received*q.unit_cost,0) AS CHAR),
      'remaining_value',CAST(ROUND(q.quantity_remaining*q.unit_cost,0) AS CHAR),'received_at',q.received_at,'expires_on',q.expires_on,'notes',q.notes,
      'status',CASE WHEN q.expires_on IS NOT NULL AND q.expires_on<CURDATE() THEN 'expired'
        WHEN q.quantity_remaining=0 THEN 'depleted'
        WHEN q.expires_on BETWEEN CURDATE() AND DATE_ADD(CURDATE(),INTERVAL 30 DAY) THEN 'expiring' ELSE 'available' END
    )),JSON_ARRAY()) FROM (
      SELECT b.id,b.batch_code,b.product_id,p.product_code,p.name AS product_name,b.supplier_id,s.supplier_code,s.name AS supplier_name,
        b.received_by,u.username,b.quantity_received,b.quantity_remaining,b.unit_cost,b.received_at,b.expires_on,b.notes
      FROM inventory_batches b JOIN products p ON p.id=b.product_id
      LEFT JOIN suppliers s ON s.id=b.supplier_id JOIN users u ON u.id=b.received_by
      WHERE 1=1${supplier_sql}${from_sql}${to_sql}${status_sql}${search_sql}
      ORDER BY b.id DESC LIMIT $((10#$limit))
    ) q;")" || { api_set_error 500 'Gagal membaca direktori batch dari database.'; return 0; }
    api_set_success 'Direktori batch berhasil dimuat.' "${result:-[]}"
}

api_route_inventory_batch_detail() {
    inventory_api__method GET || return 0
    local id result
    id="$(api_query_param id 2>/dev/null || true)"
    [[ "$id" =~ ^[1-9][0-9]{0,19}$ ]] || { api_set_error 422 'ID batch tidak valid.'; return 0; }

    result="$(db_query "SELECT JSON_OBJECT(
      'id',b.id,'batch_code',b.batch_code,'product_id',b.product_id,'product_code',p.product_code,'product_name',p.name,
      'supplier_id',b.supplier_id,'supplier_code',s.supplier_code,'supplier_name',s.name,
      'received_by',b.received_by,'username',u.username,'quantity_received',b.quantity_received,'quantity_remaining',b.quantity_remaining,
      'unit_cost',CAST(b.unit_cost AS CHAR),'purchase_value',CAST(ROUND(b.quantity_received*b.unit_cost,0) AS CHAR),
      'remaining_value',CAST(ROUND(b.quantity_remaining*b.unit_cost,0) AS CHAR),'received_at',b.received_at,'expires_on',b.expires_on,'notes',b.notes,
      'status',CASE WHEN b.expires_on IS NOT NULL AND b.expires_on<CURDATE() THEN 'expired'
        WHEN b.quantity_remaining=0 THEN 'depleted'
        WHEN b.expires_on BETWEEN CURDATE() AND DATE_ADD(CURDATE(),INTERVAL 30 DAY) THEN 'expiring' ELSE 'available' END,
      'sold_quantity',COALESCE((SELECT SUM(bd.quantity) FROM stock_movement_batch_details bd JOIN stock_movements sm ON sm.id=bd.movement_id WHERE bd.batch_id=b.id AND sm.movement_type='SALE'),0),
      'out_quantity',COALESCE((SELECT SUM(bd.quantity) FROM stock_movement_batch_details bd JOIN stock_movements sm ON sm.id=bd.movement_id WHERE bd.batch_id=b.id AND sm.movement_type='OUT'),0),
      'expired_quantity',COALESCE((SELECT SUM(bd.quantity) FROM stock_movement_batch_details bd JOIN stock_movements sm ON sm.id=bd.movement_id WHERE bd.batch_id=b.id AND sm.movement_type='EXPIRED'),0),
      'adjustment_down_quantity',COALESCE((SELECT SUM(bd.quantity) FROM stock_movement_batch_details bd JOIN stock_movements sm ON sm.id=bd.movement_id WHERE bd.batch_id=b.id AND sm.movement_type='ADJUSTMENT' AND sm.stock_after<sm.stock_before),0),
      'movements',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT(
        'movement_id',m.movement_id,'movement_type',m.movement_type,'quantity',m.quantity,
        'unit_cost',CAST(m.unit_cost_snapshot AS CHAR),'cost_total',m.cost_total,
        'stock_before',m.stock_before,'stock_after',m.stock_after,'created_at',m.created_at,
        'username',m.username,'invoice_number',m.invoice_number,'notes',m.notes
      )) FROM (
        SELECT sm.id AS movement_id,sm.movement_type,bd.quantity,bd.unit_cost_snapshot,bd.cost_total,
          sm.stock_before,sm.stock_after,sm.created_at,mu.username,t.invoice_number,sm.notes,bd.id AS detail_id
        FROM stock_movement_batch_details bd JOIN stock_movements sm ON sm.id=bd.movement_id
        JOIN users mu ON mu.id=sm.user_id LEFT JOIN transactions t ON t.id=sm.transaction_id
        WHERE bd.batch_id=b.id ORDER BY sm.created_at DESC,sm.id DESC,bd.id DESC LIMIT 500
      ) m),JSON_ARRAY())
    ) FROM inventory_batches b JOIN products p ON p.id=b.product_id
      LEFT JOIN suppliers s ON s.id=b.supplier_id JOIN users u ON u.id=b.received_by
      WHERE b.id=${id} LIMIT 1;")" || { api_set_error 500 'Gagal membaca detail batch dari database.'; return 0; }
    if [[ -z "$result" || "$result" == 'NULL' ]]; then
        api_set_error 404 'Batch tidak ditemukan.'
        return 0
    fi
    api_set_success 'Detail batch berhasil dimuat.' "$result"
}
