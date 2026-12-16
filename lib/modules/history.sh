#!/usr/bin/env bash
# MINI POS - History business logic
# Owner: Hasan
# Read-only queries against transactions and transaction_details.

[[ "${_MINI_POS_HISTORY_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_HISTORY_LOADED=1

history__error() {
    printf 'history: %s\n' "$1" >&2
}

history__require_db() {
    declare -F db_query >/dev/null 2>&1 || {
        history__error 'db_query() belum tersedia. Muat lib/bootstrap.sh terlebih dahulu.'
        return 1
    }
}


# history_list [date_from] [date_to] [invoice_search]
history_list() {
    (( $# <= 3 )) || {
        history__error 'penggunaan: history_list [date_from] [date_to] [invoice_search]'
        return 1
    }

    history__require_db || return 1

    local date_from="${1-}"
    local date_to="${2-}"
    local invoice_search="${3-}"
    local where_clause="WHERE 1=1"
    local checked_from checked_to escaped_invoice result

    if [[ -n "$date_from" || -n "$date_to" ]]; then
        [[ "$date_from" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ &&
           "$date_to" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || {
            history__error 'tanggal harus berformat YYYY-MM-DD dan diisi keduanya.'
            return 1
        }

        checked_from="$(date -d "$date_from" +%Y-%m-%d 2>/dev/null)" || {
            history__error 'tanggal awal tidak valid.'
            return 1
        }
        checked_to="$(date -d "$date_to" +%Y-%m-%d 2>/dev/null)" || {
            history__error 'tanggal akhir tidak valid.'
            return 1
        }

        [[ "$checked_from" == "$date_from" && "$checked_to" == "$date_to" ]] || {
            history__error 'tanggal tidak valid.'
            return 1
        }

        [[ "$date_from" < "$date_to" || "$date_from" == "$date_to" ]] || {
            history__error 'tanggal awal tidak boleh melebihi tanggal akhir.'
            return 1
        }

        where_clause+=" AND created_at >= '$date_from'
            AND created_at < DATE_ADD('$date_to', INTERVAL 1 DAY)"
    fi

    if [[ -n "$invoice_search" ]]; then
        validate_text "Invoice" "$invoice_search" 40 || return 1
        escaped_invoice="$(db_escape "$invoice_search")" || return 2
        where_clause+=" AND invoice_number LIKE '%${escaped_invoice}%'"
    fi

    result="$(db_query "SELECT COALESCE(JSON_ARRAYAGG(JSON_OBJECT(
        'id', id,
        'invoice_number', invoice_number,
        'user_id', user_id,
        'total', total,
        'paid', paid,
        'change_amount', change_amount,
        'created_at', created_at
    )), JSON_ARRAY())
    FROM (
        SELECT id, invoice_number, user_id, total, paid,
               change_amount, created_at
        FROM transactions
        $where_clause
        ORDER BY created_at DESC, id DESC
        LIMIT 50
    ) AS recent;")" || {
        history__error 'gagal mengambil riwayat transaksi.'
        return 2
    }

    printf '%s\n' "${result:-[]}"
}
# history_detail
# Menampilkan detail transaksi berdasarkan ID.
history_detail() {
    (( $# == 1 )) || {
        history__error 'penggunaan: history_detail <id>'
        return 1
    }

    history__require_db || return 1

    local transaction_id
    transaction_id="$(validate_uint "$1")" || {
        history__error 'ID transaksi harus berupa angka positif.'
        return 1
    }

    local result

    result="$(db_query "SELECT JSON_OBJECT(
        'id', t.id,
        'invoice_number', t.invoice_number,
        'user_id', t.user_id,
        'total', t.total,
        'paid', t.paid,
        'change_amount', t.change_amount,
        'created_at', t.created_at,
        'details', COALESCE((
            SELECT JSON_ARRAYAGG(JSON_OBJECT(
                'product_id', td.product_id,
                'product_code', td.product_code_snapshot,
                'product_name', td.product_name_snapshot,
                'unit_price', td.unit_price,
                'quantity', td.quantity,
                'subtotal', td.subtotal
            ))
            FROM transaction_details td
            WHERE td.transaction_id = t.id
        ), JSON_ARRAY())
    )
    FROM transactions t
    WHERE t.id = ${transaction_id};")" || {
        history__error 'gagal mengambil detail transaksi.'
        return 2
    }

    if [[ -z "$result" ]]; then
        printf '{}\n'
        return 0
    fi

    printf '%s\n' "$result"
}