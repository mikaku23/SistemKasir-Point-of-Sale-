#!/bin/bash
# MINI MART - Inventory CLI interface (owner: Rafis).
# This layer only collects terminal input and renders JSON from business logic.
[[ "${_MINI_POS_CLI_INVENTORY_LOADED:-0}" == "1" ]] && return 0

if ! declare -F mini_pos_format_idr >/dev/null 2>&1; then
    source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)/lib/core/format.sh"
fi
_MINI_POS_CLI_INVENTORY_LOADED=1

cli_inventory__render_list() {
    local json="${1:-[]}" count
    jq -e 'type == "array"' >/dev/null 2>&1 <<< "$json" || { printf 'Respons Inventory bukan JSON array.\n' >&2; return 1; }
    count="$(jq 'length' <<< "$json")"
    if [[ "$count" == 0 ]]; then printf 'Belum ada barang aktif untuk ditampilkan.\n'; return 0; fi
    printf '\n%-5s %-10s %-23s %7s %7s %15s %18s %-10s %9s\n' 'ID' 'KODE' 'NAMA BARANG' 'STOK' 'MIN' 'HPP RATA2/UNIT' 'NILAI PERSEDIAAN' 'EXPIRED' 'SISA HARI'
    printf '%s\n' '---------------------------------------------------------------------------------------------------------------'
    while IFS=$'\t' read -r id code name stock min_stock average_cost stock_value expiry days; do
        id="$(mini_pos_code_value "$id")"
        code="$(mini_pos_code_value "$code")"
        name="$(mini_pos_code_value "$name")"
        [[ "$average_cost" != null && -n "$average_cost" ]] || { [[ "$stock" == 0 ]] && average_cost='-' || average_cost='Belum valuasi'; }
        [[ "$stock_value" != null && "$stock_value" != 'null' ]] || stock_value='0'
        [[ "$expiry" != null && "$expiry" != 'null' && -n "$expiry" ]] || expiry='-'
        [[ "$days" != null && "$days" != 'null' && -n "$days" ]] || days='-'
        if [[ "$average_cost" != '-' && "$average_cost" != 'Belum valuasi' ]]; then average_cost="$(mini_pos_format_idr "$average_cost")"; fi
        stock_value="$(mini_pos_format_idr "$stock_value")"
        printf '%-5s %-10.10s %-23.23s %7s %7s %15s %18s %-10s %9s\n' \
          "$id" "$code" "$name" "$stock" "$min_stock" "$average_cost" "$stock_value" "$expiry" "$days"
    done < <(jq -r '.[] | [((.id // 0)|tostring),(if .product_code == null or .product_code == "" then "0" else (.product_code|tostring) end),(if .name == null or .name == "" then "0" else (.name|tostring) end),(.stock // 0|tostring),(.min_stock // 0|tostring),(.average_cost // "null"),(.stock_value // "null"),(.next_expiry // "null"),(.days_to_expiry // "null")] | @tsv' <<< "$json")
    printf '\n%s barang aktif. Nilai stok = jumlah (batch tersisa x modal batch).\n' "$count"
}

cli_inventory__show_result() {
    local result="${1-}" product_code product_name stock average batch_id movement_type movement_id quantity before after cost notes supplier_name
    jq -e 'type == "object" and has("product")' >/dev/null 2>&1 <<< "$result" || { printf 'Respons operasi stok tidak valid.\n' >&2; return 1; }
    product_code="$(mini_pos_code_value "$(jq -r '.product.product_code // 0' <<< "$result")")"
    product_name="$(mini_pos_code_value "$(jq -r '.product.name // 0' <<< "$result")")"
    stock="$(jq -r '.product.stock // 0' <<< "$result")"
    average="$(jq -r '.product.average_cost // "null"' <<< "$result")"
    printf '\nBarang   : %s\n' "$(mini_pos_code_pair "$product_code" "$product_name")"
    printf 'Stok     : %s unit\n' "$stock"
    if [[ "$average" == null ]]; then printf 'HPP rata : Belum tersedia\n'; else printf 'HPP rata : %s per unit\n' "$(mini_pos_format_idr "$average")"; fi
    supplier_name="$(jq -r '.supplier.name // empty' <<< "$result")"
    [[ -z "$supplier_name" ]] || printf 'Supplier : %s\n' "$supplier_name"
    batch_id="$(jq -r '.batch_id // empty' <<< "$result")"
    if [[ -n "$batch_id" ]]; then printf 'Batch    : %s | Expired: %s\n' "$(mini_pos_code_value "$(jq -r '.batch_code // 0' <<< "$result")")" "$(jq -r '.expires_on // "Tidak kedaluwarsa"' <<< "$result")"; fi
    if jq -e '.movement != null' >/dev/null 2>&1 <<< "$result"; then
        movement_id="$(jq -r '.movement.id' <<< "$result")"; movement_type="$(jq -r '.movement.movement_type' <<< "$result")"
        quantity="$(jq -r '.movement.quantity' <<< "$result")"; before="$(jq -r '.movement.stock_before' <<< "$result")"; after="$(jq -r '.movement.stock_after' <<< "$result")"
        cost="$(jq -r '.movement.cost_total // 0' <<< "$result")"; notes="$(jq -r '.movement.notes // "-"' <<< "$result")"
        printf 'Movement : #%s / %s\n' "$(mini_pos_code_value "$movement_id")" "$movement_type"
        printf 'Jumlah   : %s unit\n' "$quantity"
        printf 'Stok     : %s -> %s\n' "$before" "$after"
        printf 'Nilai HPP: %s\n' "$(mini_pos_format_idr "$cost")"
        printf 'Catatan  : %s\n' "$notes"
    fi
}

cli_inventory__list() {
    local search="${1-}" low_stock="${2:-0}" result
    if result="$(inventory_list "$search" "$low_stock")"; then
        cli_inventory__render_list "$result"
    else
        printf 'Gagal memuat data stok.\n' >&2
        return 1
    fi
}

cli_inventory__add() {
    local product_id quantity unit_cost expiry_days notes result supplier_id supplier_data count
    printf '\n========== STOK MASUK (IN) ==========\n'
    printf 'Kode batch dibuat otomatis: BATCH-ID-BARANG-SUPPLIER-YYMMDD.\n'
    printf '\nPilih supplier yang memasok barang ini. Supplier wajib dipilih agar batch dapat ditelusuri.\n'
    supplier_data="$(supplier_list active)" || { printf 'Gagal memuat daftar supplier.\n' >&2; return 1; }
    count="$(jq 'length' <<< "$supplier_data")"
    if [[ "$count" == 0 ]]; then
        printf 'Belum ada supplier aktif. Tambahkan supplier melalui menu [9] Kelola Supplier terlebih dahulu.\n' >&2
        return 1
    fi
    printf '\n%-5s %-14s %-28s %-20s %-18s\n' 'ID' 'KODE' 'NAMA SUPPLIER' 'KONTAK' 'TELEPON'
    printf '%s\n' '-----------------------------------------------------------------------------------------'
    while IFS=$'\t' read -r id code name contact phone; do
        id="$(mini_pos_code_value "$id")"
        code="$(mini_pos_code_value "$code")"
        name="$(mini_pos_code_value "$name")"
        [[ -n "$contact" && "$contact" != null ]] || contact='-'
        [[ -n "$phone" && "$phone" != null ]] || phone='-'
        printf '%-5s %-14.14s %-28.28s %-20.20s %-18.18s\n' "$id" "$code" "$name" "$contact" "$phone"
    done < <(jq -r '.[] | select(.is_active==1) | [((.id // 0)|tostring),(if .supplier_code == null or .supplier_code == "" then "0" else (.supplier_code|tostring) end),(if .name == null or .name == "" then "0" else (.name|tostring) end),(if .contact_person == null or .contact_person == "" then "-" else (.contact_person|tostring) end),(if .phone == null or .phone == "" then "-" else (.phone|tostring) end)] | @tsv' <<< "$supplier_data")
    printf '\n'
    read -r -p 'Masukkan ID supplier dari daftar di atas: ' supplier_id
    if ! jq -e --arg id "$supplier_id" 'any(.[]; (.id|tostring)==$id and .is_active==1)' >/dev/null <<< "$supplier_data"; then
        printf 'ID supplier tidak valid atau supplier tidak aktif. Stok masuk dibatalkan.\n' >&2
        return 1
    fi
    printf '\n'
    read -r -p 'ID barang                 : ' product_id
    read -r -p 'Jumlah diterima           : ' quantity
    read -r -p 'Modal beli per unit (Rp) : ' unit_cost
    read -r -p 'Masa berlaku (hari, 365 = 1 tahun, 0 = tanpa expired): ' expiry_days
    expiry_days="${expiry_days:-365}"
    read -r -p 'Catatan (opsional)        : ' notes
    if [[ "$quantity" =~ ^[0-9]+$ && "$unit_cost" =~ ^[0-9]+$ ]] && (( quantity > 0 && unit_cost > 0 )); then
        if (( quantity <= 9007199254740991 / unit_cost )); then
            printf 'Total modal batch         : %s\n' "$(mini_pos_format_idr "$((quantity * unit_cost))")"
        else
            printf 'Total modal batch         : terlalu besar untuk dihitung di CLI.\n'
        fi
    else
        printf 'Jumlah dan modal harus berupa angka bulat.\n' >&2
        return 1
    fi
    if result="$(inventory_add "${CLI_USER_ID:-}" "$product_id" "$quantity" "$unit_cost" "$expiry_days" "$notes" IN "$supplier_id")"; then
        printf '\nStok masuk berhasil dicatat.\n'
        cli_inventory__show_result "$result"
    else
        printf 'Stok masuk gagal. Periksa ID supplier, barang, jumlah, modal, dan status valuasi barang.\n' >&2
        return 1
    fi
}

cli_inventory__issue() {
    local product_id quantity notes confirm result
    printf '\n========== STOK KELUAR MANUAL (OUT) ==========\n'
    read -r -p 'ID barang          : ' product_id
    read -r -p 'Jumlah dikeluarkan : ' quantity
    read -r -p 'Alasan/catatan     : ' notes
    read -r -p 'Konfirmasi catat stok keluar? [y/N]: ' confirm
    case "$confirm" in y|Y|yes|YES) ;; *) printf 'Stok keluar dibatalkan.\n'; return 0 ;; esac
    if result="$(inventory_issue "${CLI_USER_ID:-}" "$product_id" "$quantity" "$notes")"; then
        printf '\nStok keluar berhasil dicatat.\n'
        cli_inventory__show_result "$result"
    else
        printf 'Stok keluar gagal. Stok tidak boleh menjadi negatif dan modal harus tervaluasi.\n' >&2
        return 1
    fi
}

cli_inventory__adjust() {
    local product_id new_stock unit_cost expiry_days notes confirm result current
    printf '\n========== PENYESUAIAN STOK (ADJUSTMENT) ==========\n'
    read -r -p 'ID barang             : ' product_id
    read -r -p 'Stok aktual/target baru: ' new_stock
    current="$(product_find --id "$product_id" 2>/dev/null | jq -r '.stock // 0' 2>/dev/null || printf 0)"
    unit_cost=''; expiry_days=365
    if [[ "$new_stock" =~ ^[0-9]+$ && "$current" =~ ^[0-9]+$ ]] && (( new_stock > current )); then
        printf 'Stok bertambah %s unit. Modal diperlukan untuk valuasi batch baru.\n' "$((new_stock-current))"
        read -r -p 'Modal per unit (Rp) : ' unit_cost
        read -r -p 'Masa berlaku (hari, default 365; 0 = tanpa expired): ' expiry_days
        expiry_days="${expiry_days:-365}"
    fi
    read -r -p 'Alasan koreksi        : ' notes
    read -r -p 'Konfirmasi penyesuaian stok? [y/N]: ' confirm
    case "$confirm" in y|Y|yes|YES) ;; *) printf 'Penyesuaian stok dibatalkan.\n'; return 0 ;; esac
    if [[ -n "$unit_cost" ]]; then
        if result="$(inventory_adjust "${CLI_USER_ID:-}" "$product_id" "$new_stock" "$unit_cost" "$expiry_days" "$notes")"; then
            cli_inventory__show_result "$result"
        else
            printf 'Penyesuaian stok gagal. Tidak ada perubahan saldo yang diterapkan.\n' >&2
            return 1
        fi
    else
        if result="$(inventory_adjust "${CLI_USER_ID:-}" "$product_id" "$new_stock" "$notes")"; then
            cli_inventory__show_result "$result"
        else
            printf 'Penyesuaian stok gagal. Tidak ada perubahan saldo yang diterapkan.\n' >&2
            return 1
        fi
    fi
}

cli_inventory__opening_valuation() {
    local product_id unit_cost expiry_days notes result
    printf '\n========== VALUASI SALDO STOK LAMA ==========\n'
    printf 'Gunakan hanya untuk stok yang sudah ada sebelum batch tracking diterapkan.\n'
    read -r -p 'ID barang             : ' product_id
    read -r -p 'Modal per unit (Rp)   : ' unit_cost
    read -r -p 'Masa berlaku (hari, default 365; 0 = tanpa expired): ' expiry_days
    expiry_days="${expiry_days:-365}"
    read -r -p 'Catatan sumber modal  : ' notes
    [[ "$unit_cost" =~ ^[0-9]+$ && "$expiry_days" =~ ^[0-9]+$ ]] || { printf 'Modal dan hari expired harus berupa angka bulat.\n' >&2; return 1; }
    [[ -n "$notes" ]] || { printf 'Catatan sumber modal wajib diisi.\n' >&2; return 1; }
    if result="$(inventory_opening_valuation "${CLI_USER_ID:-}" "$product_id" "$unit_cost" "$expiry_days" "$notes")"; then
        printf '\nSaldo lama berhasil divaluasi. Jumlah stok tidak ditambah; hanya batch dan HPP pembuka yang dibuat.\n'
        printf 'Barang : %s\n' "$(mini_pos_code_pair "$(jq -r '.product.product_code // 0' <<< "$result")" "$(jq -r '.product.name // 0' <<< "$result")")"
        printf 'Stok   : %s unit\n' "$(jq -r '.product.stock' <<< "$result")"
        printf 'HPP/unit: %s\n' "$(mini_pos_format_idr "$(jq -r '.product.average_cost' <<< "$result")")"
        printf 'Batch  : %s\n' "$(mini_pos_code_value "$(jq -r '.batch_code // 0' <<< "$result")")"
    else
        printf 'Valuasi gagal. Tidak ada saldo stok yang diubah.\n' >&2
        return 1
    fi
}

cli_inventory__history() {
    local product_id movement_type limit result count
    printf '\n========== RIWAYAT PERGERAKAN STOK ==========\n'

    # Present the available filters before asking for values, so CLI users
    # understand the expected input instead of guessing IDs or movement codes.
    printf '\nFilter yang tersedia:\n'
    printf '  ID barang : kosong untuk semua barang, atau masukkan ID barang.\n'
    printf '  Jenis     : all, IN, OUT, ADJUSTMENT, SALE, EXPIRED.\n'
    printf '  Baris     : 1 sampai 100 (default 30).\n\n'
    read -r -p 'ID barang (kosong = semua): ' product_id
    read -r -p 'Jenis pergerakan [all/IN/OUT/ADJUSTMENT/SALE/EXPIRED] (default all): ' movement_type
    movement_type="${movement_type:-all}"
    read -r -p 'Jumlah baris [1-100] (default 30): ' limit
    limit="${limit:-30}"

    if ! result="$(inventory_history "$product_id" "$movement_type" "$limit")"; then
        printf 'Gagal memuat riwayat pergerakan stok. Periksa filter yang dimasukkan.\n' >&2
        return 1
    fi
    jq -e 'type == "array"' >/dev/null 2>&1 <<< "$result" || {
        printf 'Respons riwayat pergerakan stok tidak valid.\n' >&2
        return 1
    }
    count="$(jq 'length' <<< "$result")"
    if [[ "$count" == 0 ]]; then
        printf 'Tidak ada riwayat pergerakan untuk filter tersebut.\n'
        return 0
    fi

    printf '\nRINGKASAN RIWAYAT: %s pergerakan ditemukan\n' "$count"
    printf '%s\n' '=========================================================================================================='
    while IFS=$'\t' read -r id created type code quantity before after batch_code unit_cost cost_total supplier_code supplier_name username transaction_id invoice_number notes product_name; do
        batch_code="$(mini_pos_code_value "$batch_code")"
        [[ -n "$unit_cost" && "$unit_cost" != null ]] || unit_cost='—'
        [[ -n "$cost_total" && "$cost_total" != null ]] || cost_total='—'
        [[ -n "$supplier_name" && "$supplier_name" != null && "$supplier_name" != '—' ]] || supplier_name='Supplier tidak tercatat (batch historis)'
        supplier_code="$(mini_pos_code_value "$supplier_code")"
        [[ -n "$username" && "$username" != null ]] || username='—'
        transaction_id="$(mini_pos_code_value "$transaction_id")"
        invoice_number="$(mini_pos_code_value "$invoice_number")"
        if [[ "$invoice_number" != '0' ]]; then transaction_id="$invoice_number"; elif [[ "$transaction_id" != '0' ]]; then transaction_id="ID ${transaction_id}"; else transaction_id='0'; fi
        [[ -n "$notes" && "$notes" != null ]] || notes='—'
        supplier_name="$(mini_pos_code_pair "$supplier_code" "$supplier_name")"
        printf '\n[%s] %s  |  %s\n' "$id" "$created" "$type"
        printf '  Barang       : %s\n' "$(mini_pos_code_pair "$code" "$product_name")"
        printf '  Perubahan    : %s unit (stok %s → %s)\n' "$quantity" "$before" "$after"
        printf '  Batch        : %s\n' "$batch_code"
        if [[ "$unit_cost" != '—' ]]; then printf '  Modal/unit   : %s\n' "$(mini_pos_format_idr "$unit_cost")"; else printf '  Modal/unit   : Tidak tercatat\n'; fi
        if [[ "$cost_total" != '—' ]]; then printf '  Total modal  : %s\n' "$(mini_pos_format_idr "$cost_total")"; else printf '  Total modal  : Tidak tercatat\n'; fi
        printf '  Supplier     : %s\n' "$supplier_name"
        printf '  Admin / Invoice : %s / %s\n' "$username" "$transaction_id"
        printf '  Catatan      : %s\n' "$notes"
        printf '%s\n' '----------------------------------------------------------------------------------------------------------'
    done < <(jq -r '.[] | [((.id // 0)|tostring),(.created_at // "Tidak tersedia"),(.movement_type // "Tidak tersedia"),(if .product_code == null or .product_code == "" then "0" else (.product_code|tostring) end),(.quantity // 0|tostring),(.stock_before // 0|tostring),(.stock_after // 0|tostring),(if .batch_code == null or .batch_code == "" then "0" else (.batch_code|tostring) end),(.unit_cost_snapshot // "null"),(.cost_total // "null"),(if .supplier_code == null or .supplier_code == "" then "0" else (.supplier_code|tostring) end),(if .supplier_name == null or .supplier_name == "" then "Supplier tidak tercatat" else (.supplier_name|tostring) end),(if .username == null or .username == "" then "0" else (.username|tostring) end),((.transaction_id // 0)|tostring),(if .invoice_number == null or .invoice_number == "" then "0" else (.invoice_number|tostring) end),(.notes // "—"),(if .product_name == null or .product_name == "" then "0" else (.product_name|tostring) end)] | @tsv' <<< "$result")
    printf '\nTotal: %s pergerakan (maksimal %s baris). Nilai modal ditampilkan dalam Rupiah.\n' "$count" "$limit"
}

cli_inventory_menu() {
    local choice search
    while :; do
        printf '\n==============================================\n'
        printf '             PENGELOLAAN STOK\n'
        printf '==============================================\n'
        printf '[1] Lihat seluruh stok barang aktif\n'
        printf '[2] Lihat stok menipis\n'
        printf '[3] Cari stok barang\n'
        printf '[4] Stok masuk (IN)\n'
        printf '[5] Stok keluar manual (OUT)\n'
        printf '[6] Penyesuaian stok aktual (ADJUSTMENT)\n'
        printf '[7] Riwayat pergerakan stok / batch\n'
        printf '[8] Valuasi saldo stok lama (sekali per barang)\n'
        printf '[9] Kelola Supplier (CRUD dan riwayat penerimaan)\n'
        printf '[0] Kembali ke menu utama\n'
        printf '==============================================\n'
        read -r -p 'Pilih menu Inventory: ' choice
        case "$choice" in
            1) cli_inventory__list '' 0 || true ;;
            2) cli_inventory__list '' 1 || true ;;
            3)
                read -r -p 'Kode/nama barang: ' search
                cli_inventory__list "$search" 0 || true
                ;;
            4) cli_inventory__add || true ;;
            5) cli_inventory__issue || true ;;
            6) cli_inventory__adjust || true ;;
            7) cli_inventory__history || true ;;
            8) cli_inventory__opening_valuation || true ;;
            9) cli_suppliers_menu || true ;;
            0) return 0 ;;
            *) printf 'Pilihan tidak dikenal.\n' >&2 ;;
        esac
    done
}
