#!/usr/bin/env bash
# MINI POS - History CLI interface (owner: Hasan)
# Terminal interaction only. Business logic remains in lib/modules/history.sh.

cli_history__render_list() {
    local json="${1:-[]}"

    jq -e 'type == "array"' >/dev/null 2>&1 <<< "$json" || {
        printf 'Data riwayat tidak valid.\n' >&2
        return 1
    }

    local count
    count="$(jq 'length' <<< "$json")"

    if [[ "$count" == 0 ]]; then
        printf '\nTidak ada transaksi yang ditemukan.\n'
        return 0
    fi

    printf '\n%-5s %-28s %-12s %-14s %-14s %-14s\n' \
        'ID' 'INVOICE' 'KASIR' 'TOTAL' 'DIBAYAR' 'KEMBALIAN'
    printf '%s\n' '---------------------------------------------------------------------------------------------'

    while IFS=$'\t' read -r id invoice user total paid change; do
        printf '%-5s %-28.28s %-12s %-14s %-14s %-14s\n' \
            "$id" "$invoice" "$user" "$total" "$paid" "$change"
    done < <(
        jq -r '.[] | [
            (.id|tostring),
            .invoice_number,
            (.user_id|tostring),
            (.total|tostring),
            (.paid|tostring),
            (.change_amount|tostring)
        ] | @tsv' <<< "$json"
    )

    printf '\nJumlah transaksi: %s\n' "$count"
}

cli_history__list() {
    local result
    if result="$(history_list)"; then
        cli_history__render_list "$result"
    else
        printf 'Gagal mengambil riwayat transaksi.\n' >&2
        return 1
    fi
}

cli_history__search() {
    local invoice result

    printf '\n========== CARI INVOICE ==========\n'
    read -r -p 'Nomor invoice: ' invoice

    if result="$(history_list "" "" "$invoice")"; then
        cli_history__render_list "$result"
    else
        printf 'Pencarian invoice gagal.\n' >&2
        return 1
    fi
}

cli_history__filter_date() {
    local date_from date_to result

    printf '\n========== FILTER TANGGAL ==========\n'
    read -r -p 'Tanggal awal (YYYY-MM-DD): ' date_from
    read -r -p 'Tanggal akhir (YYYY-MM-DD): ' date_to

   if result="$(history_list "$date_from" "$date_to")"; then
        cli_history__render_list "$result"
    else
        printf 'Filter tanggal gagal.\n' >&2
        return 1
    fi
}

cli_history__detail() {
    local id result

    printf '\n========== DETAIL TRANSAKSI ==========\n'
    read -r -p 'ID transaksi: ' id

    if result="$(history_detail "$id")"; then
        if jq -e 'type == "object" and has("id")' >/dev/null 2>&1 <<< "$result"; then
            jq -r '
                "ID             : \(.id)",
                "Invoice        : \(.invoice_number)",
                "Kasir          : \(.user_id)",
                "Tanggal        : \(.created_at)",
                "Total          : Rp\(.total)",
                "Dibayar        : Rp\(.paid)",
                "Kembalian      : Rp\(.change_amount)",
                "",
                "                 DAFTAR PRODUK",
                "------------------------------------------------",
                (.details[] |
                    "\(.product_name) | Qty: \(.quantity) | Harga: Rp\(.unit_price) | Subtotal: Rp\(.subtotal)"
                )
            ' <<< "$result"
        else
            printf 'Transaksi tidak ditemukan.\n'
        fi
    else
        printf 'Gagal mengambil detail transaksi.\n' >&2
        return 1
    fi
}

cli_history_menu() {
    local choice

    while :; do
        printf '\n==============================================\n'
        printf '             RIWAYAT TRANSAKSI\n'
        printf '==============================================\n'
        printf '[1] Lihat semua transaksi\n'
        printf '[2] Cari berdasarkan invoice\n'
        printf '[3] Filter rentang tanggal\n'
        printf '[4] Lihat detail transaksi\n'
        printf '[0] Kembali ke menu utama\n'
        printf '==============================================\n'

        read -r -p 'Pilih menu History: ' choice

        case "$choice" in
            1) cli_history__list || true ;;
            2) cli_history__search || true ;;
            3) cli_history__filter_date || true ;;
            4) cli_history__detail || true ;;
            0) return 0 ;;
            *) printf 'Pilihan tidak dikenal.\n' >&2 ;;
        esac
    done
}
