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
