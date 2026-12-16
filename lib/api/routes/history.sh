#!/usr/bin/env bash
# MINI POS - History API routes
# Owner: Hasan
# Read-only API routes for transaction history.

api_route_history_list() {
    local invoice_search date_from date_to data rc

    invoice_search="$(api_query_param invoice_search 2>/dev/null || true)"
    date_from="$(api_query_param date_from 2>/dev/null || true)"
    date_to="$(api_query_param date_to 2>/dev/null || true)"

    if data="$(history_list "$date_from" "$date_to" "$invoice_search")"; then
        api_set_success 'Riwayat transaksi berhasil diambil.' "$data"
    else
        rc=$?
        if (( rc == 1 )); then
            api_set_error 422 'Parameter pencarian atau tanggal tidak valid.'
        else
            api_set_error 500 'Gagal mengambil riwayat transaksi.'
        fi
    fi
}


api_route_history_detail() {
    local id data rc

    id="$(api_query_param id 2>/dev/null || true)"

    if data="$(history_detail "$id")"; then
        if jq -e 'type == "object" and has("id")' >/dev/null 2>&1 <<< "$data"; then
            api_set_success 'Detail transaksi berhasil diambil.' "$data"
        else
            api_set_error 404 'Transaksi tidak ditemukan.'
        fi
    else
        rc=$?
        if (( rc == 1 )); then
            api_set_error 422 'ID transaksi tidak valid.'
        else
            api_set_error 500 'Gagal mengambil detail transaksi.'
        fi
    fi
}
