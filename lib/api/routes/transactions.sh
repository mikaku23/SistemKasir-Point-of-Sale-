#!/bin/bash
# Transactions API routes. All prices, stock and HPP remain authoritative in Bash/DB.
# Validate one item at a time instead of jq's all(generator; condition). This is
# compatible with the jq builds commonly shipped with Git for Windows as well
# as jq on Ubuntu, while preserving strict numeric validation.
api_transactions_items_valid() {
    local item_json item_count=0 items_json

    jq -e 'type == "object" and (.items | type == "array") and (.items | length > 0)' \
        >/dev/null 2>&1 <<< "${API_JSON:-}" || return 1

    # Capture jq output before reading it. This avoids process-substitution edge
    # cases seen with some jq.exe/MSYS combinations and propagates parse errors.
    items_json="$(jq -c '.items[]' <<< "$API_JSON")" || return 1
    [[ -n "$items_json" ]] || return 1

    while IFS= read -r item_json; do
        jq -e '
            type == "object"
            and (.product_id | type == "number" and . == floor and . >= 1 and . <= 9007199254740991)
            and (.quantity | type == "number" and . == floor and . >= 1 and . <= 4294967295)
        ' >/dev/null 2>&1 <<< "$item_json" || return 1
        item_count=$((item_count + 1))
    done <<< "$items_json"

    (( item_count > 0 ))
}

api_transactions_collect_items() {
    local product_id quantity items_tsv
    API_TRANSACTION_ITEMS=()
    items_tsv="$(jq -r '.items[] | [(.product_id|tostring),(.quantity|tostring)] | @tsv' <<< "$API_JSON")" || return 1
    [[ -n "$items_tsv" ]] || return 1
    while IFS=$'\t' read -r product_id quantity; do
        [[ "$product_id" =~ ^[0-9]+$ && "$quantity" =~ ^[0-9]+$ ]] || return 1
        API_TRANSACTION_ITEMS+=("${product_id}:${quantity}")
    done <<< "$items_tsv"
    (( ${#API_TRANSACTION_ITEMS[@]} > 0 ))
}

api_route_transactions_calculate() {
    local result rc
    local -a API_TRANSACTION_ITEMS=()

    if ! api_transactions_items_valid || ! api_transactions_collect_items; then
        api_set_error 422 'Keranjang harus berisi ID barang dan jumlah berupa bilangan bulat positif.'
        return
    fi

    if result="$(transaction_calculate_total "${API_TRANSACTION_ITEMS[@]}")"; then
        api_set_success 'Perhitungan keranjang berhasil.' "$result"
        return
    else
        rc=$?
    fi
    case "$rc" in
        1) api_set_error 422 'Keranjang tidak valid.' ;;
        *) api_set_error 500 'Gagal menghitung keranjang dari database.' ;;
    esac
}

# Transactions API route. All business checks and prices are authoritative in Bash/DB.
api_route_transactions_create() {
    local paid result rc product_id quantity
    local -a items=()

    if ! jq -e '
        type == "object"
        and (.paid | type == "number" and . == floor and . >= 0 and . <= 9007199254740991)
    ' >/dev/null 2>&1 <<< "$API_JSON" || ! api_transactions_items_valid; then
        api_set_error 422 'Pembayaran dan seluruh item harus berupa bilangan bulat positif dalam rentang yang diizinkan.'
        return
    fi

    paid="$(jq -r '.paid | tostring' <<< "$API_JSON")"
    if ! api_transactions_collect_items; then
        api_set_error 422 'Format item transaksi tidak valid.'
        return
    fi
    items=("${API_TRANSACTION_ITEMS[@]}")

    if result="$(transaction_create "$SESSION_USER_ID" "$paid" "${items[@]}")"; then
        api_set_success 'Transaksi berhasil disimpan.' "$result"
        return
    else
        rc=$?
    fi

    case "$rc" in
        1) api_set_error 422 'Input transaksi tidak valid.' ;;
        3) api_set_error 422 'Transaksi ditolak. Periksa status barang, stok, batch, dan HPP.' ;;
        5) api_set_error 422 'Pembayaran kurang. Periksa total terbaru dan masukkan nominal yang mencukupi.' ;;
        *) api_set_error 500 'Transaksi gagal disimpan. Periksa log server/database.' ;;
    esac
}

api_route_tax_current() {
    local result
    if result="$(tax_get_current)"; then api_set_success 'Pengaturan PPN berhasil dimuat.' "$result"
    else api_set_error 500 'Gagal membaca pengaturan PPN.'; fi
}
api_route_tax_set() {
    local value result rc
    value="$(jq -er 'if has("tax_percent") then (.tax_percent|tostring) else error("missing") end' <<< "$API_JSON" 2>/dev/null)" || { api_set_error 422 'tax_percent wajib diisi.'; return; }
    if result="$(tax_set "$value")"; then api_set_success 'Pengaturan PPN berhasil disimpan.' "$result"
    else rc=$?; (( rc==1 )) && api_set_error 422 'Persentase PPN tidak valid.' || api_set_error 500 'Gagal menyimpan PPN.'; fi
}
api_route_tax_delete() {
    if tax_delete >/dev/null; then api_set_success 'PPN dinonaktifkan untuk transaksi berikutnya.' 'null'
    else api_set_error 500 'Gagal menonaktifkan PPN.'; fi
}
api_route_promos_list() {
    local filter result
    filter="$(api_query_param filter 2>/dev/null || true)"; filter="${filter:-all}"
    if result="$(promo_list "$filter")"; then api_set_success 'Daftar promo berhasil dimuat.' "$result"
    else api_set_error 500 'Gagal memuat promo.'; fi
}
api_route_promos_create() {
    local id percent days result rc
    id="$(jq -er '.product_id|select(type=="number" and .==floor and .>0)|tostring' <<< "$API_JSON" 2>/dev/null)" || { api_set_error 422 'product_id tidak valid.'; return; }
    percent="$(jq -er '.discount_percent|tostring' <<< "$API_JSON" 2>/dev/null)" || { api_set_error 422 'discount_percent tidak valid.'; return; }
    days="$(jq -er '.duration_days|select(type=="number" and .==floor and .>=1 and .<=3650)|tostring' <<< "$API_JSON" 2>/dev/null)" || { api_set_error 422 'duration_days harus 1–3650 hari.'; return; }
    if result="$(promo_create "$id" "$percent" "$days")"; then api_set_success 'Promo berhasil dibuat.' "$result"
    else rc=$?; (( rc==1 )) && api_set_error 422 'Data promo tidak valid.' || api_set_error 409 'Promo gagal dibuat; pastikan produk aktif.'; fi
}
api_route_promos_update() {
    local id percent days result rc
    id="$(jq -er '.id|select(type=="number" and .==floor and .>0)|tostring' <<< "$API_JSON" 2>/dev/null)" || { api_set_error 422 'id promo tidak valid.'; return; }
    percent="$(jq -er '.discount_percent|tostring' <<< "$API_JSON" 2>/dev/null)" || { api_set_error 422 'discount_percent tidak valid.'; return; }
    days="$(jq -er '.duration_days|select(type=="number" and .==floor and .>=1 and .<=3650)|tostring' <<< "$API_JSON" 2>/dev/null)" || { api_set_error 422 'duration_days tidak valid.'; return; }
    if result="$(promo_update "$id" "$percent" "$days")"; then api_set_success 'Promo berhasil diperbarui.' "$result"
    else rc=$?; (( rc==1 )) && api_set_error 422 'Input promo tidak valid.' || api_set_error 404 'Promo tidak ditemukan.'; fi
}
api_route_promos_delete() {
    local id
    id="$(jq -er '.id|select(type=="number" and .==floor and .>0)|tostring' <<< "$API_JSON" 2>/dev/null)" || { api_set_error 422 'id promo tidak valid.'; return; }
    if promo_delete "$id" >/dev/null; then api_set_success 'Promo dihentikan.' 'null'
    else api_set_error 500 'Gagal menghentikan promo.'; fi
}
