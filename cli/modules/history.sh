#!/bin/bash
# CLI History: input/output terminal only; data is read from shared business functions.
[[ "${_MINI_POS_CLI_HISTORY_LOADED:-0}" == "1" ]] && return 0

if ! declare -F mini_pos_format_idr >/dev/null 2>&1; then
    source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)/lib/core/format.sh"
fi
_MINI_POS_CLI_HISTORY_LOADED=1

cli_history_menu() {
    local from to search rows id detail choice
    while :; do
        printf '\n========== RIWAYAT TRANSAKSI ==========' 
        printf '\n[1] Tampilkan riwayat\n[2] Lihat detail transaksi\n[0] Kembali\n'
        read -r -p 'Pilih menu: ' choice
        case "$choice" in
            1)
                read -r -p "Tanggal awal [$(date +%Y-%m-01)]: " from; from="${from:-$(date +%Y-%m-01)}"
                read -r -p "Tanggal akhir [$(date +%F)]: " to; to="${to:-$(date +%F)}"
                read -r -p 'Cari nomor invoice (opsional): ' search
                if rows="$(history_list "$from" "$to" "$search" 100)"; then
                    if [[ "$(jq 'length' <<< "$rows")" == 0 ]]; then printf 'Tidak ada transaksi pada periode tersebut.\n'
                    else
                        printf '\n%-6s %-24s %-19s %15s %15s %8s %15s\n' 'ID' 'INVOICE' 'WAKTU' 'SUBTOTAL' 'DISKON' 'PPN' 'TOTAL'
                        printf '%s\n' '---------------------------------------------------------------------------------------------------------------'
                        jq -r '.[] | [((.id // 0)|tostring),(if .invoice_number == null or .invoice_number == "" then "0" else (.invoice_number|tostring) end),(.created_at // "Tidak tersedia"),(.subtotal // 0|tostring),(.discount_total // 0|tostring),((.tax_percent // 0|tostring)+"%"),(.total // 0|tostring)] | @tsv' <<< "$rows" |
                        while IFS=$'\t' read -r id invoice created subtotal discount tax total; do printf '%-6s %-24.24s %-19.19s %15s %15s %8s %15s\n' "$id" "$invoice" "$created" "$(mini_pos_format_idr "$subtotal")" "$(mini_pos_format_idr "$discount")" "$tax" "$(mini_pos_format_idr "$total")"; done
                    fi
                else printf 'Gagal mengambil riwayat. Periksa filter/database.\n' >&2; fi
                ;;
            2)
                read -r -p 'ID transaksi: ' id
                if detail="$(history_detail "$id")"; then
                    printf '\nInvoice      : %s\n' "$(mini_pos_code_value "$(jq -r '.invoice_number // 0' <<< "$detail")")"
                    printf 'Waktu        : %s\n' "$(jq -r '.created_at' <<< "$detail")"
                    printf 'Subtotal     : %s\n' "$(mini_pos_format_idr "$(jq -r '.subtotal' <<< "$detail")")"
                    printf 'Total promo  : %s\n' "$(mini_pos_format_idr "$(jq -r '.discount_total' <<< "$detail")")"
                    printf 'PPN          : %s%% (%s)\n' "$(jq -r '.tax_percent' <<< "$detail")" "$(mini_pos_format_idr "$(jq -r '.tax_amount' <<< "$detail")")"
                    printf 'TOTAL        : %s\n' "$(mini_pos_format_idr "$(jq -r '.total' <<< "$detail")")"
                    printf 'Dibayar      : %s\n' "$(mini_pos_format_idr "$(jq -r '.paid' <<< "$detail")")"
                    printf 'Kembalian    : %s\n' "$(mini_pos_format_idr "$(jq -r '.change_amount' <<< "$detail")")"
                    printf '\nRincian barang dan asal batch:\n'
                    while IFS= read -r item; do
                        printf -- '- %s x%s | Harga asli %s | Harga akhir %s | Subtotal %s\n' \
                          "$(mini_pos_code_pair "$(jq -r '.product_code // 0' <<< "$item")" "$(jq -r '.name // 0' <<< "$item")")" "$(jq -r '.quantity' <<< "$item")" \
                          "$(mini_pos_format_idr "$(jq -r '.original_unit_price' <<< "$item")")" \
                          "$(mini_pos_format_idr "$(jq -r '.unit_price' <<< "$item")")" \
                          "$(mini_pos_format_idr "$(jq -r '.subtotal' <<< "$item")")"
                        while IFS=$'\t' read -r batch_code batch_qty batch_cost batch_total expiry; do
                            printf '    Batch: %s | %s unit | HPP/unit %s | HPP terpakai %s | Expired: %s\n' \
                              "$(mini_pos_code_value "$batch_code")" "$batch_qty" "$(mini_pos_format_idr "$batch_cost")" "$(mini_pos_format_idr "$batch_total")" "$expiry"
                        done < <(jq -r '.batch_allocations[]? | [(if .batch_code == null or .batch_code == "" then "0" else (.batch_code|tostring) end),(.quantity // 0|tostring),(.unit_cost // 0|tostring),(.cost_total // 0|tostring),(.expires_on // "Tanpa expired")] | @tsv' <<< "$item")
                    done < <(jq -c '.items[]' <<< "$detail")
                    printf 'HPP total    : %s\n' "$(mini_pos_format_idr "$(jq -r '.cost_total // 0' <<< "$detail")")"
                else printf 'Transaksi tidak ditemukan atau ID tidak valid.\n' >&2; fi
                ;;
            0) return 0 ;;
            *) printf 'Pilihan tidak dikenal.\n' >&2 ;;
        esac
    done
}
