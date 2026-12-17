#!/bin/bash
# MINI POS - Riwayat transaksi read-only. Snapshot transaksi tidak diubah.
[[ "${_MINI_POS_HISTORY_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_HISTORY_LOADED=1
history__error() { printf 'history: %s\n' "$1" >&2; }
history__date() {
    local value="${1-}" normalized
    [[ "$value" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || return 1
    normalized="$(date -d "$value" +%F 2>/dev/null)" || return 1
    [[ "$normalized" == "$value" ]] || return 1
    printf '%s' "$value"
}
history_list() {
    (( $# <= 4 )) || { history__error 'penggunaan: history_list [tanggal_awal] [tanggal_akhir] [invoice] [limit]'; return 1; }
    local from="${1-}" to="${2-}" search="${3-}" limit="${4:-100}" escaped date_filter='1=1' result
    if [[ -n "$from" || -n "$to" ]]; then
        [[ -n "$from" && -n "$to" ]] || { history__error 'tanggal awal dan akhir harus diisi berpasangan.'; return 1; }
        from="$(history__date "$from")" && to="$(history__date "$to")" || { history__error 'tanggal harus valid dengan format YYYY-MM-DD.'; return 1; }
        [[ "$from" < "$to" || "$from" == "$to" ]] || { history__error 'tanggal awal tidak boleh melewati tanggal akhir.'; return 1; }
        date_filter="t.created_at >= '${from} 00:00:00' AND t.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)"
    fi
    [[ "$limit" =~ ^[0-9]+$ ]] || return 1
    while [[ ${#limit} -gt 1 && ${limit:0:1} == 0 ]]; do limit="${limit:1}"; done
    (( limit >= 1 && limit <= 200 )) || return 1
    (( ${#search} <= 40 )) && [[ ! "$search" =~ [[:cntrl:]] ]] || return 1
    escaped="$(db_escape "$search")" || return 2
    result="$(db_query "SELECT COALESCE(JSON_ARRAYAGG(JSON_OBJECT(
      'id',r.id,'invoice_number',r.invoice_number,'subtotal',r.subtotal,'discount_total',r.discount_total,
      'tax_percent',CAST(r.tax_percent_snapshot AS CHAR),'tax_amount',r.tax_amount,'total',r.total,
      'paid',r.paid,'change_amount',r.change_amount,'item_count',r.item_count,'quantity_total',r.quantity_total,'created_at',r.created_at
    )),JSON_ARRAY()) FROM (
      SELECT t.id,t.invoice_number,t.subtotal,t.discount_total,t.tax_percent_snapshot,t.tax_amount,t.total,t.paid,t.change_amount,
        (SELECT COUNT(*) FROM transaction_details d WHERE d.transaction_id=t.id) item_count,
        (SELECT COALESCE(SUM(d.quantity),0) FROM transaction_details d WHERE d.transaction_id=t.id) quantity_total,t.created_at
      FROM transactions t WHERE ${date_filter} AND ('${escaped}'='' OR t.invoice_number LIKE '%${escaped}%')
      ORDER BY t.created_at DESC,t.id DESC LIMIT ${limit}
    ) r;")" || { history__error 'gagal mengambil riwayat transaksi.'; return 2; }
    printf '%s\n' "${result:-[]}"
}
history_detail() {
    (( $# == 1 )) || { history__error 'penggunaan: history_detail <transaction_id>'; return 1; }
    transaction_get_detail "$1"
}
