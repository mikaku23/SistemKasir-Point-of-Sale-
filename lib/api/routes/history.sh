#!/bin/bash
# MINI POS - History API routes (owner: Hasan). Read-only endpoints.
history_api__method() {
    [[ "${API_METHOD:-GET}" == GET ]] || { api_set_error 405 'Action History hanya menerima GET.'; return 1; }
}

api_route_history_list() {
    history_api__method || return 0
    local from to search limit result rc
    from="$(api_query_param date_from 2>/dev/null || true)"; from="${from-}"
    to="$(api_query_param date_to 2>/dev/null || true)"; to="${to-}"
    search="$(api_query_param invoice_search 2>/dev/null || api_query_param search 2>/dev/null || true)"
    limit="$(api_query_param limit 2>/dev/null || true)"; limit="${limit:-100}"
    if result="$(history_list "$from" "$to" "$search" "$limit" 2>/dev/null)"; then
        api_set_success 'Riwayat transaksi berhasil dimuat.' "$result"
    else
        rc=$?
        case "$rc" in 1) api_set_error 422 'Filter riwayat tidak valid.' ;; *) api_set_error 500 'Gagal mengambil riwayat transaksi.' ;; esac
    fi
}

api_route_history_detail() {
    history_api__method || return 0
    local id result rc
    id="$(api_query_param id 2>/dev/null || true)"
    [[ "$id" =~ ^[0-9]{1,20}$ ]] || { api_set_error 422 'ID transaksi tidak valid.'; return 0; }
    if result="$(history_detail "$id" 2>/dev/null)"; then api_set_success 'Detail transaksi ditemukan.' "$result"
    else rc=$?; case "$rc" in 1) api_set_error 422 'ID transaksi tidak valid.' ;; 3) api_set_error 404 'Transaksi tidak ditemukan.' ;; *) api_set_error 500 'Gagal mengambil detail transaksi.' ;; esac; fi
}
