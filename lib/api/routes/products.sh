#!/bin/bash
# MINI POS - Products API routes (owner: Bahram)
# Authentication and CSRF are enforced by the central router before dispatch.
# This file validates HTTP input and delegates all business rules to products.sh.

[[ "${_MINI_POS_PRODUCTS_API_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_PRODUCTS_API_LOADED=1

product_api__method() {
    local expected="$1"
    [[ "${API_METHOD:-GET}" == "$expected" ]] || {
        api_set_error 405 "Action Products harus menggunakan metode ${expected}."
        return 1
    }
}

product_api__body_text() {
    local key="$1" body="${API_JSON-}"
    [[ -n "$body" ]] || body='{}'
    jq -er --arg key "$key" 'if has($key) and (.[$key] | type == "string") and ((.[$key] | contains("\u0000")) | not) then .[$key] else error("field harus berupa string tanpa NUL") end' <<< "$body" 2>/dev/null
}

# JavaScript JSON numbers are exact only through Number.MAX_SAFE_INTEGER.
# Enforce that bound at the HTTP boundary; the Bash CLI still validates the
# complete BIGINT UNSIGNED / INT UNSIGNED database ranges without float math.
product_api__body_uint() {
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

product_api__error_from_rc() {
    local rc="$1" operation="${2:-memproses barang}"
    case "$rc" in
        1) api_set_error 422 "Input tidak valid untuk ${operation}." ;;
        2) api_set_error 500 "Terjadi kesalahan database saat ${operation}." ;;
        3) api_set_error 404 'Barang tidak ditemukan.' ;;
        4) api_set_error 409 'Kode barang sudah digunakan.' ;;
        *) api_set_error 500 "Gagal ${operation}." ;;
    esac
}

api_route_products_list() {
    product_api__method GET || return 0
    local status search low_stock result rc
    status="$(api_query_param status 2>/dev/null || true)"; status="${status:-active}"
    search="$(api_query_param search 2>/dev/null || true)"
    low_stock="$(api_query_param low_stock 2>/dev/null || true)"; low_stock="${low_stock:-0}"
    if result="$(product_list "$status" "$search" "$low_stock" 2>/dev/null)"; then
        api_set_success 'Daftar barang berhasil dimuat.' "$result"
    else
        rc=$?
        product_api__error_from_rc "$rc" 'memuat daftar barang'
    fi
}

api_route_products_find() {
    product_api__method GET || return 0
    local id search status result rc
    id="$(api_query_param id 2>/dev/null || true)"
    search="$(api_query_param search 2>/dev/null || true)"
    status="$(api_query_param status 2>/dev/null || true)"; status="${status:-all}"
    if [[ -n "$id" && -n "$search" ]]; then
        api_set_error 422 'Gunakan parameter id atau search, tidak keduanya.'
        return 0
    elif [[ -n "$id" ]]; then
        if result="$(product_find --id "$id" 2>/dev/null)"; then api_set_success 'Barang ditemukan.' "$result"
        else rc=$?; product_api__error_from_rc "$rc" 'mencari barang'; fi
    elif [[ -n "$search" ]]; then
        if result="$(product_find --search "$search" "$status" 2>/dev/null)"; then api_set_success 'Hasil pencarian barang berhasil dimuat.' "$result"
        else rc=$?; product_api__error_from_rc "$rc" 'mencari barang'; fi
    else
        api_set_error 422 'Parameter id atau search wajib diisi.'
    fi
}

api_route_products_create() {
    product_api__method POST || return 0
    local code name price min_stock result rc
    code="$(product_api__body_text product_code)" || { api_set_error 422 'product_code wajib berupa string.'; return 0; }
    name="$(product_api__body_text name)" || { api_set_error 422 'name wajib berupa string.'; return 0; }
    price="$(product_api__body_uint price 1)" || { api_set_error 422 'price wajib berupa integer Rupiah lebih besar dari nol.'; return 0; }
    min_stock="$(product_api__body_uint min_stock 0 4294967295)" || { api_set_error 422 'min_stock wajib berupa integer 0 sampai 4294967295.'; return 0; }
    if result="$(product_create "$code" "$name" "$price" "$min_stock" 2>/dev/null)"; then
        api_set_success 'Barang berhasil ditambahkan. Stok awal adalah 0.' "$result"
    else
        rc=$?; product_api__error_from_rc "$rc" 'menambahkan barang'
    fi
}

api_route_products_update() {
    product_api__method POST || return 0
    local id code name price min_stock result rc
    id="$(product_api__body_uint id 1)" || { api_set_error 422 'id wajib berupa integer positif.'; return 0; }
    code="$(product_api__body_text product_code)" || { api_set_error 422 'product_code wajib berupa string.'; return 0; }
    name="$(product_api__body_text name)" || { api_set_error 422 'name wajib berupa string.'; return 0; }
    price="$(product_api__body_uint price 1)" || { api_set_error 422 'price wajib berupa integer Rupiah lebih besar dari nol.'; return 0; }
    min_stock="$(product_api__body_uint min_stock 0 4294967295)" || { api_set_error 422 'min_stock wajib berupa integer 0 sampai 4294967295.'; return 0; }
    if result="$(product_update "$id" "$code" "$name" "$price" "$min_stock" 2>/dev/null)"; then
        api_set_success 'Data barang berhasil diperbarui. Stok tidak diubah.' "$result"
    else
        rc=$?; product_api__error_from_rc "$rc" 'memperbarui barang'
    fi
}

api_route_products_delete() {
    product_api__method POST || return 0
    local id result rc
    id="$(product_api__body_uint id 1)" || { api_set_error 422 'id wajib berupa integer positif.'; return 0; }
    if result="$(product_delete "$id" 2>/dev/null)"; then
        api_set_success 'Barang berhasil dinonaktifkan.' "$result"
    else
        rc=$?; product_api__error_from_rc "$rc" 'menonaktifkan barang'
    fi
}

api_route_products_restore() {
    product_api__method POST || return 0
    local id result rc
    id="$(product_api__body_uint id 1)" || { api_set_error 422 'id wajib berupa integer positif.'; return 0; }
    if result="$(product_restore "$id" 2>&1)"; then api_set_success 'Barang berhasil dipulihkan.' "$result"
    else rc=$?; product_api__error_from_rc "$rc" 'memulihkan barang'; fi
}
