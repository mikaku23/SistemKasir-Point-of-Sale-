#!/bin/bash
# CLI cashier UI. All totals, tax, promo, HPP and FEFO are calculated by shared Bash/SQL.
[[ "${_MINI_POS_CLI_TRANSACTIONS_LOADED:-0}" == "1" ]] && return 0

if ! declare -F mini_pos_format_idr >/dev/null 2>&1; then
    source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)/lib/core/format.sh"
fi
_MINI_POS_CLI_TRANSACTIONS_LOADED=1

cli_transactions__tax_menu() {
    local current id rate choice result
    current="$(tax_get_current)" || { printf 'Tidak dapat membaca pengaturan PPN.\n' >&2; return 1; }
    printf '\n========== PENGATURAN PPN =========\n'
    if [[ "$(jq -r '.is_active' <<< "$current")" == true || "$(jq -r '.is_active' <<< "$current")" == 1 ]]; then
        printf 'PPN aktif: %s%% (ID pengaturan #%s)\n' "$(jq -r '.tax_percent // 0' <<< "$current")" "$(mini_pos_code_value "$(jq -r '.id // 0' <<< "$current")")"
    else printf 'PPN belum diaktifkan. Default transaksi: 0%%.\n'; fi
    printf '[1] Buat / ubah PPN\n[2] Hapus (nonaktifkan) PPN\n[0] Kembali\n'
    read -r -p 'Pilih: ' choice
    case "$choice" in
      1)
        read -r -p 'Persentase PPN (contoh 11 atau 11.00): ' rate
        if result="$(tax_set "$rate")"; then printf 'Pengaturan PPN tersimpan: %s%%.\n' "$(jq -r '.tax_percent' <<< "$result")"; else printf 'Gagal menyimpan PPN.\n' >&2; fi
        ;;
      2)
        read -r -p 'Nonaktifkan PPN untuk transaksi berikutnya? [y/N]: ' id
        case "$id" in y|Y|yes|YES) tax_delete && printf 'PPN dinonaktifkan. Transaksi lama tetap menyimpan snapshot pajaknya.\n' ;; *) printf 'Dibatalkan.\n' ;; esac
        ;;
      0) return 0 ;;
      *) printf 'Pilihan tidak dikenal.\n' ;;
    esac
}

cli_transactions__promo_menu() {
    local choice rows product_id percent days promo_id confirm result
    while :; do
      printf '\n========== KELOLA PROMO BARANG =========\n'
      printf '[1] Lihat semua promo (aktif / terjadwal / berakhir)\n[2] Buat promo\n[3] Ubah promo\n[4] Hapus / hentikan promo\n[0] Kembali\n'
      read -r -p 'Pilih: ' choice
      case "$choice" in
        1)
          if rows="$(promo_list all)"; then
            if [[ "$(jq 'length' <<< "$rows")" == 0 ]]; then printf 'Belum ada data promo.\n'
            else
              printf '\n%-5s %-5s %-22s %8s %-22s %-22s %20s\n' 'ID' 'PROD' 'NAMA BARANG' 'DISKON' 'MULAI' 'BERAKHIR' 'STATUS'
              jq -r '.[] | [.id,.product_id,.product_name,(.discount_percent+"%"),.starts_at,.ends_at,.status] | @tsv' <<< "$rows" |
              while IFS=$'\t' read -r a b c d e f g; do printf '%-5s %-5s %-22.22s %8s %-22.22s %-22.22s %20s\n' "$a" "$b" "$c" "$d" "$e" "$f" "$g"; done
            fi
          else printf 'Gagal memuat promo.\n' >&2; fi
          ;;
        2)
          product_list active | jq -r '.[] | [((.id // 0)|tostring),(if .product_code == null or .product_code == "" then "0" else (.product_code|tostring) end),(if .name == null or .name == "" then "0" else (.name|tostring) end),(.price // 0|tostring)] | @tsv' | while IFS=$'\t' read -r pid pcode pname pprice; do printf "ID %s | %s | %s | Harga %s\n" "$pid" "$pcode" "$pname" "$(mini_pos_format_idr "$pprice")"; done
          read -r -p 'ID barang: ' product_id
          read -r -p 'Diskon persen: ' percent
          read -r -p 'Masa aktif (hari): ' days
          if result="$(promo_create "$product_id" "$percent" "$days")"; then printf 'Promo berhasil dibuat untuk %s sampai %s.\n' "$(jq -r '.product_name' <<< "$result")" "$(jq -r '.ends_at' <<< "$result")"; else printf 'Pembuatan promo gagal.\n' >&2; fi
          ;;
        3)
          rows="$(promo_list all)" || return 1
          jq -r '.[] | "#\(.id) | \(.product_name) | \(.discount_percent)% | \(.status)"' <<< "$rows"
          read -r -p 'ID promo: ' promo_id; read -r -p 'Diskon baru (%): ' percent; read -r -p 'Reset masa aktif (hari dari sekarang): ' days
          promo_update "$promo_id" "$percent" "$days" && printf 'Promo diperbarui.\n' || printf 'Perubahan promo gagal.\n' >&2
          ;;
        4)
          rows="$(promo_list active)" || return 1
          jq -r '.[] | "#\(.id) | \(.product_name) | \(.discount_percent)%"' <<< "$rows"
          read -r -p 'ID promo yang dihentikan: ' promo_id
          read -r -p 'Hentikan promo? [y/N]: ' confirm
          case "$confirm" in y|Y|yes|YES) promo_delete "$promo_id" && printf 'Promo dihentikan. Histori promo tetap tersimpan.\n' ;; *) printf 'Dibatalkan.\n' ;; esac
          ;;
        0) return 0 ;;
        *) printf 'Pilihan tidak dikenal.\n' ;;
      esac
    done
}

cli_transactions__print_receipt() {
    local detail="${1-}" item_count item
    jq -e 'type == "object" and (.items|type == "array")' >/dev/null 2>&1 <<< "$detail" || {
        printf 'Struk tidak dapat dirender: detail transaksi tidak valid.\n' >&2; return 1;
    }
    item_count="$(jq '.items|length' <<< "$detail")"
    printf '\n+--------------------------------------------------------------+\n'
    printf '|                         MINI POS                             |\n'
    printf '|                    BUKTI PEMBAYARAN                          |\n'
    printf '+--------------------------------------------------------------+\n'
    printf 'Invoice : %s\n' "$(mini_pos_code_value "$(jq -r '.invoice_number // 0' <<< "$detail")")"
    printf 'Tanggal : %s\n' "$(jq -r '.created_at' <<< "$detail")"
    printf 'Kasir   : %s\n' "$(jq -r '.cashier // "Admin"' <<< "$detail")"
    printf '%s\n' '---------------------------------------------------------------'
    while IFS= read -r item; do
        printf '%s\n' "$(mini_pos_code_pair "$(jq -r '.product_code // empty' <<< "$item")" "$(jq -r '.name // empty' <<< "$item")")"
        printf '  %s x %s = %s\n' "$(jq -r '.quantity' <<< "$item")" \
          "$(mini_pos_format_idr "$(jq -r '.unit_price' <<< "$item")")" \
          "$(mini_pos_format_idr "$(jq -r '.subtotal' <<< "$item")")"
        if [[ "$(jq -r '.promo_percent // 0' <<< "$item")" != 0 ]]; then
            printf '  Harga asli %s | Promo %s%% | Hemat %s\n' \
              "$(mini_pos_format_idr "$(jq -r '.original_unit_price' <<< "$item")")" \
              "$(jq -r '.promo_percent' <<< "$item")" \
              "$(mini_pos_format_idr "$(jq -r '.discount_subtotal' <<< "$item")")"
        fi
        while IFS=$'\t' read -r batch_code batch_qty batch_cost batch_total batch_expiry; do
            printf '  %s: %s unit | HPP/unit %s | HPP batch %s | Expired: %s\n' "$batch_code" "$batch_qty" "$(mini_pos_format_idr "$batch_cost")" "$(mini_pos_format_idr "$batch_total")" "$batch_expiry"
        done < <(jq -r '.batch_allocations[]? | [(if .batch_code == null or .batch_code == "" then "0" else (.batch_code|tostring) end),(.quantity // 0|tostring),(.unit_cost // 0|tostring),(.cost_total // 0|tostring),(.expires_on // "Tanpa expired")] | @tsv' <<< "$item")
    done < <(jq -c '.items[]' <<< "$detail")
    printf '%s\n' '---------------------------------------------------------------'
    printf '%-30s %s\n' 'Penjualan bersih' "$(mini_pos_format_idr "$(jq -r '.subtotal' <<< "$detail")")"
    printf '%-30s %s\n' 'Potongan promo' "$(mini_pos_format_idr "$(jq -r '.discount_total' <<< "$detail")")"
    printf '%-30s %s\n' "PPN ($(jq -r '.tax_percent' <<< "$detail")%)" "$(mini_pos_format_idr "$(jq -r '.tax_amount' <<< "$detail")")"
    printf '%s\n' '==============================================================='
    printf '%-30s %s\n' 'TOTAL BAYAR' "$(mini_pos_format_idr "$(jq -r '.total' <<< "$detail")")"
    printf '%-30s %s\n' 'Uang diterima' "$(mini_pos_format_idr "$(jq -r '.paid' <<< "$detail")")"
    printf '%-30s %s\n' 'KEMBALIAN' "$(mini_pos_format_idr "$(jq -r '.change_amount' <<< "$detail")")"
    printf '%s\n' '==============================================================='
    printf 'Jumlah jenis barang: %s\n' "$item_count"
    printf 'Terima kasih telah berbelanja.\n'
    printf '+--------------------------------------------------------------+\n'
}

cli_transactions__sale() {
    local product_id quantity paid quote result ready total
    local -a cart=()
    printf '\n=========================================\n'
    printf '             TRANSAKSI BARU\n'
    printf '=========================================\n'
    printf 'Daftar barang aktif (harga asli -> harga akhir, stok tersedia):\n'
    if ! product_list active | jq -r '.[] | [((.id // 0)|tostring),(if .product_code == null or .product_code == "" then "0" else (.product_code|tostring) end),(if .name == null or .name == "" then "0" else (.name|tostring) end),(.price // 0|tostring),((.final_price // .price // 0)|tostring),((.promo_percent // 0)|tostring),(.stock // 0|tostring)] | @tsv' | while IFS=$'\t' read -r pid pcode pname original final promo qty; do printf 'ID %s | %s | %s | %s -> %s | Promo %s%% | Stok %s\n' "$pid" "$pcode" "$pname" "$(mini_pos_format_idr "$original")" "$(mini_pos_format_idr "$final")" "$promo" "$qty"; done; then
        printf 'Gagal memuat barang.\n' >&2; return 1
    fi
    printf '\nMasukkan ID dan jumlah. Tekan Enter pada ID untuk menghitung keranjang.\n'
    while :; do
        read -r -p 'ID barang: ' product_id
        [[ -n "$product_id" ]] || break
        read -r -p 'Jumlah: ' quantity
        [[ "$product_id" =~ ^[0-9]+$ && "$quantity" =~ ^[0-9]+$ && "$quantity" -gt 0 ]] || { printf 'ID/jumlah tidak valid.\n' >&2; continue; }
        cart+=("${product_id}:${quantity}")
    done
    (( ${#cart[@]} > 0 )) || { printf 'Keranjang kosong; tidak ada transaksi dibuat.\n'; return 0; }
    if ! quote="$(transaction_calculate_total "${cart[@]}")"; then printf 'Tidak dapat menghitung keranjang.\n' >&2; return 1; fi
    printf '\nRINCIAN KERANJANG\n'
    while IFS=$'\t' read -r name qty original promo final subtotal; do printf -- '- %s x%s | Asli %s | Promo %s%% | Harga akhir %s | Subtotal %s\n' "$name" "$qty" "$(mini_pos_format_idr "$original")" "$promo" "$(mini_pos_format_idr "$final")" "$(mini_pos_format_idr "$subtotal")"; done < <(jq -r '.items[] | [(.name|tostring),(.quantity|tostring),(.original_price|tostring),((.promo_percent // 0)|tostring),(.final_price|tostring),(.subtotal|tostring)] | @tsv' <<< "$quote")
    printf '\nSubtotal setelah promo : %s\n' "$(mini_pos_format_idr "$(jq -r '.subtotal' <<< "$quote")")"
    printf 'Total potongan promo   : %s\n' "$(mini_pos_format_idr "$(jq -r '.discount_total' <<< "$quote")")"
    printf 'PPN                    : %s%% (%s)\n' "$(jq -r '.tax_percent' <<< "$quote")" "$(mini_pos_format_idr "$(jq -r '.tax_amount' <<< "$quote")")"
    printf 'TOTAL DIBAYAR          : %s\n' "$(mini_pos_format_idr "$(jq -r '.total' <<< "$quote")")"
    ready="$(jq -r '.is_ready' <<< "$quote")"; total="$(jq -r '.total' <<< "$quote")"
    if [[ "$ready" != true && "$ready" != 1 ]]; then
        printf '\nKeranjang belum siap. Barang: %s/%s | stok cukup: %s | batch bermodal: %s.\n' \
          "$(jq -r '.items_found' <<< "$quote")" "$(jq -r '.items_requested' <<< "$quote")" "$(jq -r '.items_in_stock' <<< "$quote")" "$(jq -r '.items_costed' <<< "$quote")"
        printf 'Periksa ketersediaan batch aktif dan modal stok.\n' >&2; return 3
    fi
    read -r -p 'Uang diterima (Rupiah): ' paid
    if result="$(transaction_create "$CLI_USER_ID" "$paid" "${cart[@]}")"; then
        local transaction_id detail
        transaction_id="$(jq -r '.id' <<< "$result")"
        if detail="$(transaction_get_detail "$transaction_id")"; then
            cli_transactions__print_receipt "$detail"
        else
            printf '\nTransaksi tersimpan dengan invoice %s, tetapi detail struk gagal dimuat. Gunakan menu Riwayat Transaksi.\n' "$(mini_pos_code_value "$(jq -r '.invoice_number // 0' <<< "$result")")" >&2
            printf 'TOTAL: %s | DIBAYAR: %s | KEMBALIAN: %s\n' \
              "$(mini_pos_format_idr "$(jq -r '.total' <<< "$result")")" \
              "$(mini_pos_format_idr "$(jq -r '.paid' <<< "$result")")" \
              "$(mini_pos_format_idr "$(jq -r '.change_amount' <<< "$result")")"
        fi
    else printf 'Transaksi gagal disimpan. Tidak ada stok yang dikurangi.\n' >&2; return 1; fi
}

cli_transactions_menu() {
    local choice
    while :; do
      printf '\n=========================================\n'
      printf '             TRANSAKSI PENJUALAN\n'
      printf '=========================================\n'
      printf '[1] Pengaturan PPN\n[2] Kelola promo barang\n[3] Transaksi baru / checkout\n[0] Kembali ke menu utama\n'
      printf '=========================================\n'
      read -r -p 'Pilih menu Transaksi: ' choice
      case "$choice" in
        1) cli_transactions__tax_menu || true ;;
        2) cli_transactions__promo_menu || true ;;
        3) cli_transactions__sale || true ;;
        0) return 0 ;;
        *) printf 'Pilihan tidak dikenal.\n' >&2 ;;
      esac
    done
}
