#!/bin/bash
# MINI POS - Reports API routes (owner: Haikal). Read-only endpoints.
api_route_reports_daily() {
    [[ "${API_METHOD:-GET}" == GET ]] || { api_set_error 405 'Action Reports hanya menerima GET.'; return 0; }
    local date_value result rc
    date_value="$(api_query_param date 2>/dev/null || true)"
    if [[ -n "$date_value" ]]; then
        if result="$(report_daily "$date_value" 2>/dev/null)"; then api_set_success 'Laporan harian berhasil dihitung.' "$result"
        else rc=$?; case "$rc" in 1) api_set_error 422 'Tanggal laporan tidak valid.' ;; *) api_set_error 500 'Gagal menghitung laporan harian.' ;; esac; fi
    else
        if result="$(report_daily 2>/dev/null)"; then api_set_success 'Laporan harian berhasil dihitung.' "$result"
        else rc=$?; case "$rc" in 1) api_set_error 422 'Tanggal laporan tidak valid.' ;; *) api_set_error 500 'Gagal menghitung laporan harian.' ;; esac; fi
    fi
}

# Extended period summary used by the desktop report screen.
api_route_reports_summary() {
    [[ "${API_METHOD:-GET}" == GET ]] || { api_set_error 405 'Action Reports hanya menerima GET.'; return 0; }
    local from to result rc
    from="$(api_query_param date_from 2>/dev/null || true)"; from="${from:-$(date +%Y-%m-01)}"
    to="$(api_query_param date_to 2>/dev/null || true)"; to="${to:-$(date +%F)}"
    if result="$(reports_summary "$from" "$to" 2>/dev/null)"; then api_set_success 'Laporan periode berhasil dihitung.' "$result"
    else rc=$?; case "$rc" in 1) api_set_error 422 'Rentang tanggal laporan tidak valid.' ;; *) api_set_error 500 'Gagal menghitung laporan.' ;; esac; fi
}
