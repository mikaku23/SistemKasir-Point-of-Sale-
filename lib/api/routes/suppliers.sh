#!/bin/bash
# MINI POS v5.0 — Supplier API. Router enforces session and CSRF on mutations.
[[ "${_MINI_POS_SUPPLIERS_API_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_SUPPLIERS_API_LOADED=1

suppliers_api__text() {
    local key="$1" max="$2" required="${3:-0}" value body="${API_JSON-}"
    [[ -n "$body" ]] || body='{}'
    value="$(jq -er --arg key "$key" '
      if (has($key)|not) or .[$key] == null then ""
      elif (.[$key]|type)=="string" and ((.[$key]|contains("\u0000"))|not) then .[$key]
      else error("invalid") end
    ' <<< "$body" 2>/dev/null)" || return 1
    [[ ! "$value" =~ [[:cntrl:]] ]] || return 1
    (( ${#value} <= max )) || return 1
    if [[ "$required" == 1 && -z "${value//[[:space:]]/}" ]]; then return 1; fi
    printf '%s' "$value"
}
suppliers_api__id() {
    local id body="${API_JSON-}"
    [[ -n "$body" ]] || body='{}'
    id="$(jq -er --arg key "$1" '.[$key] as $v | if ($v|type)=="number" and $v==($v|floor) and $v>0 and $v<=9007199254740991 then ($v|tostring) else error("invalid") end' <<< "$body" 2>/dev/null)" || return 1
    printf '%s' "$id"
}

api_route_suppliers_list() {
    local status search result
    status="$(api_query_param status 2>/dev/null || true)"; status="${status:-active}"
    search="$(api_query_param search 2>/dev/null || true)"
    if result="$(supplier_list "$status" "$search" 2>&1)"; then api_set_success 'Daftar supplier berhasil dimuat.' "$result"
    else api_set_error 422 "Gagal memuat supplier: ${result#suppliers: }"; fi
}
api_route_suppliers_detail() {
    local id result rc
    id="$(api_query_param id 2>/dev/null || true)"
    [[ "$id" =~ ^[1-9][0-9]*$ ]] || { api_set_error 422 'ID supplier tidak valid.'; return 0; }
    if result="$(supplier_detail "$id" 2>&1)"; then api_set_success 'Detail supplier berhasil dimuat.' "$result"
    else
        rc=$?
        case "$rc" in
            3) api_set_error 404 "Supplier tidak ditemukan: ${result#suppliers: }" ;;
            *) api_set_error 500 "Gagal membaca detail supplier: ${result#suppliers: }" ;;
        esac
    fi
}
api_route_suppliers_create() {
    local name contact phone email address notes result rc
    name="$(suppliers_api__text name 120 1)" || { api_set_error 422 'Nama supplier wajib diisi (maksimal 120 karakter).'; return 0; }
    contact="$(suppliers_api__text contact_person 100)" || { api_set_error 422 'Nama kontak tidak valid.'; return 0; }
    phone="$(suppliers_api__text phone 40)" || { api_set_error 422 'Nomor telepon tidak valid.'; return 0; }
    email="$(suppliers_api__text email 120)" || { api_set_error 422 'Email tidak valid.'; return 0; }
    address="$(suppliers_api__text address 255)" || { api_set_error 422 'Alamat tidak valid.'; return 0; }
    notes="$(suppliers_api__text notes 255)" || { api_set_error 422 'Catatan tidak valid.'; return 0; }
    if result="$(supplier_create "$name" "$contact" "$phone" "$email" "$address" "$notes" 2>&1)"; then
        api_set_success 'Supplier berhasil ditambahkan. Kode SUP dibuat otomatis.' "$result"
    else
        rc=$?
        case "$rc" in
            1) api_set_error 422 "Data supplier tidak valid: ${result#suppliers: }" ;;
            4) api_set_error 409 "Supplier tidak dapat disimpan: ${result#suppliers: }" ;;
            *) api_set_error 500 "Gagal menyimpan supplier: ${result#suppliers: }" ;;
        esac
    fi
}
api_route_suppliers_update() {
    local id name contact phone email address notes result rc
    id="$(suppliers_api__id id)" || { api_set_error 422 'ID supplier wajib berupa integer positif.'; return 0; }
    name="$(suppliers_api__text name 120 1)" || { api_set_error 422 'Nama supplier wajib diisi.'; return 0; }
    contact="$(suppliers_api__text contact_person 100)" || { api_set_error 422 'Nama kontak tidak valid.'; return 0; }
    phone="$(suppliers_api__text phone 40)" || { api_set_error 422 'Nomor telepon tidak valid.'; return 0; }
    email="$(suppliers_api__text email 120)" || { api_set_error 422 'Email tidak valid.'; return 0; }
    address="$(suppliers_api__text address 255)" || { api_set_error 422 'Alamat tidak valid.'; return 0; }
    notes="$(suppliers_api__text notes 255)" || { api_set_error 422 'Catatan tidak valid.'; return 0; }
    if result="$(supplier_update "$id" "$name" "$contact" "$phone" "$email" "$address" "$notes" 2>&1)"; then
        api_set_success 'Supplier berhasil diperbarui. Kode supplier tetap.' "$result"
    else
        rc=$?
        case "$rc" in
            1) api_set_error 422 "Data supplier tidak valid: ${result#suppliers: }" ;;
            3) api_set_error 404 "Supplier tidak ditemukan: ${result#suppliers: }" ;;
            4) api_set_error 409 "Supplier tidak dapat disimpan: ${result#suppliers: }" ;;
            *) api_set_error 500 "Gagal memperbarui supplier: ${result#suppliers: }" ;;
        esac
    fi
}
api_route_suppliers_delete() {
    local id result rc
    id="$(suppliers_api__id id)" || { api_set_error 422 'ID supplier tidak valid.'; return 0; }
    if result="$(supplier_set_active "$id" 0 2>&1)"; then api_set_success 'Supplier dinonaktifkan. Riwayat penerimaan tetap tersimpan.' "$result"
    else
        rc=$?
        case "$rc" in 3) api_set_error 404 "Supplier tidak ditemukan: ${result#suppliers: }" ;; *) api_set_error 500 "Gagal menonaktifkan supplier: ${result#suppliers: }" ;; esac
    fi
}
api_route_suppliers_status() {
    local id active result rc body="${API_JSON-}"
    [[ -n "$body" ]] || body='{}'
    id="$(suppliers_api__id id)" || { api_set_error 422 'ID supplier tidak valid.'; return 0; }
    active="$(jq -er '.is_active as $v | if $v==0 or $v==1 then ($v|tostring) else error("invalid") end' <<< "$body" 2>/dev/null)" || { api_set_error 422 'is_active harus 0 atau 1.'; return 0; }
    if result="$(supplier_set_active "$id" "$active" 2>&1)"; then api_set_success 'Status supplier berhasil diperbarui.' "$result"
    else
        rc=$?
        case "$rc" in 3) api_set_error 404 "Supplier tidak ditemukan: ${result#suppliers: }" ;; *) api_set_error 500 "Status supplier gagal diperbarui: ${result#suppliers: }" ;; esac
    fi
}
