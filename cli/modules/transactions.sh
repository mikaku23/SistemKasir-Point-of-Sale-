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
    printf '|                         MINI MART                             |\n'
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
    local product_id quantity paid paid_input quote result ready total
    local pid pcode pname original final promo qty
    local products_json fresh_products_json selected_product available_stock_raw available_stock
    local active_count sellable_count hidden_count
    local quantity_attempt max_quantity_attempts=3 quantity_ok duplicate cart_item cart_product_id
    local payment_attempt=0 max_payment_attempts=3 shortfall transaction_id detail create_rc
    local latest_quote latest_ready latest_total
    local -a cart=()

    printf '\n=========================================\n'
    printf '             TRANSAKSI BARU\n'
    printf '=========================================\n'

    # Show only products that currently have stock. Zero-stock products remain
    # available in Product Management, but should not clutter the cashier list.
    if ! products_json="$(product_list active)"; then
        printf 'Gagal memuat barang. Periksa koneksi database.\n' >&2
        return 1
    fi
    active_count="$(jq 'length' <<< "$products_json")" || return 1
    sellable_count="$(jq '[.[] | select(((.stock // 0)|tonumber? // 0) > 0)] | length' <<< "$products_json")" || return 1
    hidden_count=$((active_count - sellable_count))

    printf 'DAFTAR BARANG SIAP DIJUAL (stok tersedia > 0)\n'
    printf '%-5s %-14s %-25s %14s %14s %8s\n' 'ID' 'KODE' 'NAMA BARANG' 'HARGA ASLI' 'HARGA AKHIR' 'STOK'
    printf '%s\n' '-----------------------------------------------------------------------------------------------'
    if (( sellable_count == 0 )); then
        printf 'Belum ada barang aktif dengan stok tersedia.\n'
        printf 'Silakan lakukan Stok Masuk (IN) melalui menu Pengelolaan Stok.\n'
        return 0
    fi
    while IFS=$'\t' read -r pid pcode pname original final promo qty; do
        printf '%-5s %-14.14s %-25.25s %14s %14s %8s' \
            "$pid" "$pcode" "$pname" \
            "$(mini_pos_format_idr "$original")" \
            "$(mini_pos_format_idr "$final")" "$qty"
        [[ "${promo:-0}" != 0 && "${promo:-0}" != 0.00 ]] && printf '  Promo %s%%' "$promo"
        printf '\n'
    done < <(
        jq -r '.[] | select(((.stock // 0)|tonumber? // 0) > 0) |
          [((.id // 0)|tostring),
           (if .product_code == null or .product_code == "" then "0" else (.product_code|tostring) end),
           (if .name == null or .name == "" then "0" else (.name|tostring) end),
           (.price // 0|tostring),
           ((.final_price // .price // 0)|tostring),
           ((.promo_percent // 0)|tostring),
           (.stock // 0|tostring)] | @tsv' <<< "$products_json"
    )
    (( hidden_count > 0 )) && printf '\nInfo: %s barang aktif dengan stok 0 tidak ditampilkan.\n' "$hidden_count"

    printf '\nMasukkan ID dan jumlah. Tekan Enter pada ID untuk menghitung keranjang.\n'
    while :; do
        read -r -p 'ID barang: ' product_id
        [[ -n "$product_id" ]] || break

        if [[ ! "$product_id" =~ ^[0-9]+$ ]]; then
            printf 'ID barang harus berupa bilangan bulat positif.\n' >&2
            continue
        fi
        product_id="$(transaction__uint "$product_id" 18446744073709551615)" || {
            printf 'ID barang tidak valid atau di luar batas.\n' >&2
            continue
        }
        if [[ "$product_id" == 0 ]]; then
            printf 'ID barang harus lebih besar dari nol.\n' >&2
            continue
        fi

        duplicate=0
        for cart_item in "${cart[@]}"; do
            cart_product_id="${cart_item%%:*}"
            if [[ "$cart_product_id" == "$product_id" ]]; then
                duplicate=1
                break
            fi
        done
        if (( duplicate )); then
            printf 'Barang ID %s sudah ada di keranjang. Masukkan setiap barang satu kali saja.\n' "$product_id" >&2
            continue
        fi

        # Refresh stock after the cashier selects the product, so the quantity
        # prompt uses current stock rather than only the opening table snapshot.
        if ! fresh_products_json="$(product_list active)"; then
            printf 'Stok barang tidak dapat diverifikasi. Transaksi dihentikan.\n' >&2
            return 1
        fi
        selected_product="$(jq -c --arg id "$product_id" '[.[] | select((.id|tostring) == $id)] | .[0] // empty' <<< "$fresh_products_json")" || return 1
        if [[ -z "$selected_product" ]]; then
            printf 'Barang ID %s tidak ditemukan atau sudah tidak aktif. Pilih ID barang lain.\n' "$product_id" >&2
            continue
        fi
        available_stock_raw="$(jq -r '(.stock // 0) | tostring' <<< "$selected_product")" || return 1
        available_stock="$(transaction__uint "$available_stock_raw" 4294967295)" || {
            printf 'Data stok barang tidak valid. Transaksi dihentikan.\n' >&2
            return 1
        }
        if (( available_stock == 0 )); then
            printf 'Stok barang ID %s sudah habis. Pilih barang lain.\n' "$product_id" >&2
            continue
        fi

        quantity_attempt=0
        quantity_ok=0
        while (( quantity_attempt < max_quantity_attempts )); do
            read -r -p 'Jumlah: ' quantity
            if [[ -z "$quantity" ]]; then
                printf '\nInput jumlah dibatalkan. Transaksi dihentikan; keranjang tidak disimpan dan stok tidak berubah.\n'
                return 0
            fi
            ((quantity_attempt += 1))

            if [[ ! "$quantity" =~ ^[0-9]+$ ]]; then
                printf 'Jumlah harus berupa bilangan bulat positif. Percobaan gagal %s/%s.\n' \
                    "$quantity_attempt" "$max_quantity_attempts" >&2
            elif ! quantity="$(transaction__uint "$quantity" 4294967295)"; then
                printf 'Jumlah tidak valid atau di luar batas. Percobaan gagal %s/%s.\n' \
                    "$quantity_attempt" "$max_quantity_attempts" >&2
            elif (( quantity == 0 )); then
                printf 'Jumlah harus lebih besar dari nol. Percobaan gagal %s/%s.\n' \
                    "$quantity_attempt" "$max_quantity_attempts" >&2
            elif (( quantity > available_stock )); then
                printf 'Stok tidak cukup. Tersedia %s unit. Percobaan gagal %s/%s.\n' \
                    "$available_stock" "$quantity_attempt" "$max_quantity_attempts" >&2
            else
                quantity_ok=1
                break
            fi

            if (( quantity_attempt < max_quantity_attempts )); then
                printf 'Masukkan jumlah maksimal %s unit.\n' "$available_stock"
            fi
        done

        if (( ! quantity_ok )); then
            printf '\nBatas %s percobaan tercapai. Transaksi dibatalkan; keranjang tidak disimpan dan stok tidak berubah.\n' \
                "$max_quantity_attempts" >&2
            return 0
        fi

        cart+=("${product_id}:${quantity}")
    done

    (( ${#cart[@]} > 0 )) || { printf 'Keranjang kosong; tidak ada transaksi dibuat.\n'; return 0; }
    if ! quote="$(transaction_calculate_total "${cart[@]}")"; then
        printf 'Tidak dapat menghitung keranjang.\n' >&2
        return 1
    fi

    printf '\nRINCIAN KERANJANG\n'
    while IFS=$'\t' read -r name qty original promo final subtotal; do
        printf -- '- %s x%s | Asli %s | Promo %s%% | Harga akhir %s | Subtotal %s\n' \
            "$name" "$qty" "$(mini_pos_format_idr "$original")" "$promo" \
            "$(mini_pos_format_idr "$final")" "$(mini_pos_format_idr "$subtotal")"
    done < <(jq -r '.items[] | [(.name|tostring),(.quantity|tostring),(.original_price|tostring),((.promo_percent // 0)|tostring),(.final_price|tostring),(.subtotal|tostring)] | @tsv' <<< "$quote")

    printf '\nSubtotal setelah promo : %s\n' "$(mini_pos_format_idr "$(jq -r '.subtotal' <<< "$quote")")"
    printf 'Total potongan promo   : %s\n' "$(mini_pos_format_idr "$(jq -r '.discount_total' <<< "$quote")")"
    printf 'PPN                    : %s%% (%s)\n' "$(jq -r '.tax_percent' <<< "$quote")" "$(mini_pos_format_idr "$(jq -r '.tax_amount' <<< "$quote")")"
    printf 'TOTAL DIBAYAR          : %s\n' "$(mini_pos_format_idr "$(jq -r '.total' <<< "$quote")")"

    ready="$(jq -r '.is_ready' <<< "$quote")"
    total="$(transaction__uint "$(jq -r '.total // 0' <<< "$quote")" "$TRANSACTION_MAX_SAFE_MONEY")" || {
        printf 'Total transaksi tidak valid. Checkout dibatalkan.\n' >&2
        return 1
    }
    if [[ "$ready" != true && "$ready" != 1 ]]; then
        printf '\nKeranjang belum siap. Barang: %s/%s | stok cukup: %s | batch bermodal: %s.\n' \
            "$(jq -r '.items_found' <<< "$quote")" "$(jq -r '.items_requested' <<< "$quote")" \
            "$(jq -r '.items_in_stock' <<< "$quote")" "$(jq -r '.items_costed' <<< "$quote")"
        printf 'Periksa ketersediaan batch aktif, tanggal kedaluwarsa, dan modal batch.\n' >&2
        return 3
    fi

    # Keep the payment interaction compact: ask for money immediately after
    # the total. Only show a warning when the input is invalid or insufficient.
    while (( payment_attempt < max_payment_attempts )); do
        ((payment_attempt += 1))
        paid_input=''
        printf 'Uang diterima (Rupiah): '
        read -r paid_input

        if [[ -z "$paid_input" ]]; then
            printf '\nPembayaran dibatalkan oleh pengguna. Keranjang tidak disimpan dan stok tidak berubah.\n'
            return 0
        fi

        if ! paid="$(transaction__uint "$paid_input" "$TRANSACTION_MAX_SAFE_MONEY")"; then
            printf 'Nominal tidak valid. Percobaan gagal %s/%s.\n' \
                "$payment_attempt" "$max_payment_attempts" >&2
            if (( payment_attempt >= max_payment_attempts )); then
                printf 'Pembayaran gagal setelah %s percobaan. Transaksi dibatalkan; stok tidak berubah.\n' \
                    "$max_payment_attempts" >&2
                return 0
            fi
            continue
        fi

        if (( paid < total )); then
            shortfall=$((total - paid))
            printf 'Pembayaran kurang %s. Percobaan gagal %s/%s.\n' \
                "$(mini_pos_format_idr "$shortfall")" \
                "$payment_attempt" "$max_payment_attempts" >&2
            if (( payment_attempt < max_payment_attempts )); then
                continue
            fi
            printf 'Pembayaran gagal setelah %s percobaan. Transaksi dibatalkan; stok tidak berubah.\n' \
                "$max_payment_attempts" >&2
            return 0
        fi

        if result="$(transaction_create "$CLI_USER_ID" "$paid" "${cart[@]}")"; then
            transaction_id="$(jq -r '.id' <<< "$result")"
            if detail="$(transaction_get_detail "$transaction_id")"; then
                cli_transactions__print_receipt "$detail"
            else
                printf '\nTransaksi tersimpan dengan invoice %s, tetapi detail struk gagal dimuat. Gunakan menu Riwayat Transaksi.\n' \
                    "$(mini_pos_code_value "$(jq -r '.invoice_number // 0' <<< "$result")")" >&2
                printf 'TOTAL: %s | DIBAYAR: %s | KEMBALIAN: %s\n' \
                    "$(mini_pos_format_idr "$(jq -r '.total' <<< "$result")")" \
                    "$(mini_pos_format_idr "$(jq -r '.paid' <<< "$result")")" \
                    "$(mini_pos_format_idr "$(jq -r '.change_amount' <<< "$result")")"
            fi
            return 0
        else
            create_rc=$?
        fi

        # Return code 5 is reserved by transaction_create for a payment that
        # became insufficient after the backend refreshed its authoritative quote.
        # Refresh the amount and consume one of the same three cashier attempts.
        if (( create_rc == 5 )); then
            if ! latest_quote="$(transaction_calculate_total "${cart[@]}")"; then
                printf 'Checkout tidak dapat memverifikasi total terbaru. Tidak ada transaksi yang dikonfirmasi.\n' >&2
                return 1
            fi
            latest_ready="$(jq -r '.is_ready' <<< "$latest_quote")"
            latest_total="$(transaction__uint "$(jq -r '.total // 0' <<< "$latest_quote")" "$TRANSACTION_MAX_SAFE_MONEY")" || return 1
            if [[ "$latest_ready" != true && "$latest_ready" != 1 ]]; then
                printf 'Checkout dihentikan karena stok, batch, atau HPP berubah. Tidak ada transaksi yang disimpan.\n' >&2
                return 3
            fi
            total="$latest_total"
            if (( paid < total )); then
                shortfall=$((total - paid))
                printf 'Total diperbarui. Pembayaran kurang %s. Percobaan gagal %s/%s.\n' \
                    "$(mini_pos_format_idr "$shortfall")" \
                    "$payment_attempt" "$max_payment_attempts" >&2
                if (( payment_attempt < max_payment_attempts )); then
                    continue
                fi
                printf 'Batas percobaan tercapai. Transaksi dibatalkan; stok tidak berubah.\n' >&2
                return 0
            fi
        fi

        printf 'Transaksi gagal disimpan. Tidak ada stok yang dikurangi.\n' >&2
        return 1
    done

    printf 'Pembayaran tidak berhasil. Transaksi dibatalkan; stok tidak berubah.\n' >&2
    return 0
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
