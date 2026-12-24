#!/bin/bash
# MINI MART v5.0 — Supplier CLI. Data rules live in lib/modules/suppliers.sh.
[[ "${_MINI_POS_CLI_SUPPLIERS_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_CLI_SUPPLIERS_LOADED=1
if ! declare -F mini_pos_format_idr >/dev/null 2>&1; then
    source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)/lib/core/format.sh"
fi

cli_suppliers__list() {
    local status="${1:-active}" search="${2-}" data count
    data="$(supplier_list "$status" "$search")" || { printf 'Gagal memuat supplier.\n' >&2; return 1; }
    count="$(jq 'length' <<< "$data")"
    printf '\nDAFTAR SUPPLIER (%s)\n' "$status"
    if [[ "$count" == 0 ]]; then printf 'Belum ada supplier. Tambahkan supplier terlebih dahulu.\n'; return 0; fi
    printf '%-5s %-14s %-28s %-20s %-18s %-9s\n' 'ID' 'KODE' 'NAMA' 'KONTAK' 'TELEPON' 'STATUS'
    printf '%s\n' '----------------------------------------------------------------------------------------------------'
    while IFS=$'\t' read -r id code name contact phone active; do
        id="$(mini_pos_code_value "$id")"
        code="$(mini_pos_code_value "$code")"
        name="$(mini_pos_code_value "$name")"
        [[ -n "$contact" && "$contact" != null ]] || contact='-'
        [[ -n "$phone" && "$phone" != null ]] || phone='-'
        [[ "$active" == 1 ]] && active='Aktif' || active='Nonaktif'
        printf '%-5s %-14.14s %-28.28s %-20.20s %-18.18s %-9s\n' "$id" "$code" "$name" "$contact" "$phone" "$active"
    done < <(jq -r '.[] | [((.id // 0)|tostring), (if .supplier_code == null or .supplier_code == "" then "0" else (.supplier_code|tostring) end), (if .name == null or .name == "" then "0" else (.name|tostring) end), (if .contact_person == null or .contact_person == "" then "-" else (.contact_person|tostring) end), (if .phone == null or .phone == "" then "-" else (.phone|tostring) end), ((.is_active // 0)|tostring)] | @tsv' <<< "$data")
    printf '\nTotal: %s supplier.\n' "$count"
}

# Print a labelled value and wrap long addresses/notes without breaking the layout.
cli_suppliers__print_field() {
    local label="${1-}" value="${2-}" first=1 line
    [[ -n "$value" && "$value" != null ]] || value='—'
    while IFS= read -r line; do
        if (( first )); then
            printf '  %-19s : %s\n' "$label" "$line"
            first=0
        else
            printf '  %-19s   %s\n' '' "$line"
        fi
    done < <(printf '%s\n' "$value" | fold -s -w 52)
}

cli_suppliers__detail() {
    local id data status batch_count index=0
    read -r -p 'ID supplier: ' id
    data="$(supplier_detail "$id")" || { printf 'Supplier tidak ditemukan atau gagal dibaca.\n' >&2; return 1; }

    status="$(jq -r 'if .is_active==1 then "AKTIF" else "NONAKTIF" end' <<< "$data")"
    batch_count="$(jq -r '.batch_count // 0' <<< "$data")"

    printf '\n'
    printf '%s\n' '======================================================================'
    printf '%s\n' '                           DETAIL SUPPLIER'
    printf '%s\n' '======================================================================'
    printf '\n%s\n' 'PROFIL SUPPLIER'
    printf '%s\n' '----------------------------------------------------------------------'
    cli_suppliers__print_field 'ID Supplier' "$(mini_pos_code_value "$(jq -r '.id // 0' <<< "$data")")"
    cli_suppliers__print_field 'Kode Supplier' "$(mini_pos_code_value "$(jq -r '.supplier_code // 0' <<< "$data")")"
    cli_suppliers__print_field 'Nama Supplier' "$(mini_pos_code_value "$(jq -r '.name // 0' <<< "$data")")"
    cli_suppliers__print_field 'Status' "$status"
    cli_suppliers__print_field 'Nama Kontak' "$(jq -r '.contact_person // empty' <<< "$data")"
    cli_suppliers__print_field 'Telepon' "$(jq -r '.phone // empty' <<< "$data")"
    cli_suppliers__print_field 'Email' "$(jq -r '.email // empty' <<< "$data")"
    cli_suppliers__print_field 'Alamat' "$(jq -r '.address // empty' <<< "$data")"
    cli_suppliers__print_field 'Catatan' "$(jq -r '.notes // empty' <<< "$data")"

    printf '\n%s\n' 'RINGKASAN PENERIMAAN'
    printf '%s\n' '----------------------------------------------------------------------'
    printf '  %-25s : %s batch\n' 'Jumlah batch' "$batch_count"
    printf '  %-25s : %s unit\n' 'Total unit diterima' "$(jq -r '.received_units // 0' <<< "$data")"
    printf '  %-25s : %s unit\n' 'Sisa unit persediaan' "$(jq -r '.remaining_units // 0' <<< "$data")"
    printf '  %-25s : %s\n' 'Total nilai pembelian' "$(mini_pos_format_idr "$(jq -r '.purchase_value // 0' <<< "$data")")"

    printf '\n%s\n' 'RIWAYAT PENERIMAAN TERBARU'
    printf '%s\n' '----------------------------------------------------------------------'
    if [[ "$batch_count" == 0 || "$(jq '(.recent_receipts // [])|length' <<< "$data")" == 0 ]]; then
        printf '  Belum ada penerimaan barang dari supplier ini.\n'
    else
        while IFS=$'\t' read -r batch batch_code code name qty remaining unit_cost purchase received expires; do
            ((index+=1))
            printf '  %d. %s\n' "$index" "$batch_code"
            printf '     Barang        : %s\n' "$(mini_pos_code_pair "$code" "$name")"
            printf '     Tanggal masuk : %s\n' "$received"
            printf '     Kuantitas     : %s unit diterima | %s unit tersisa\n' "$qty" "$remaining"
            printf '     Modal         : %s/unit | Nilai batch %s\n' \
                "$(mini_pos_format_idr "$unit_cost")" "$(mini_pos_format_idr "$purchase")"
            printf '     Kedaluwarsa   : %s\n' "$expires"
            printf '\n'
        done < <(jq -r '.recent_receipts[]? | [((.batch_id // 0)|tostring),(if .batch_code == null or .batch_code == "" then "0" else (.batch_code|tostring) end),(if .product_code == null or .product_code == "" then "0" else (.product_code|tostring) end),(if .product_name == null or .product_name == "" then "0" else (.product_name|tostring) end),(.quantity_received // 0|tostring),(.quantity_remaining // 0|tostring),(.unit_cost // 0|tostring),(.purchase_value // 0|tostring),(if .received_at == null or .received_at == "" then "Tidak tersedia" else (.received_at|tostring) end),(.expires_on // "Tanpa kedaluwarsa")] | @tsv' <<< "$data")
    fi
    printf '%s\n' '======================================================================'
}

cli_suppliers__create() {
    local name contact phone email address notes result
    printf '\n========== TAMBAH SUPPLIER =========\n'
    printf 'Kode supplier dibuat otomatis oleh sistem dengan format SUP-YY-NNN.\n'
    read -r -p 'Nama supplier         : ' name
    read -r -p 'Nama kontak (opsional): ' contact
    read -r -p 'Nomor telepon         : ' phone
    read -r -p 'Email (opsional)      : ' email
    read -r -p 'Alamat (opsional)     : ' address
    read -r -p 'Catatan (opsional)    : ' notes
    if result="$(supplier_create "$name" "$contact" "$phone" "$email" "$address" "$notes")"; then
        printf '\nSupplier berhasil ditambahkan. Kode: %s\n' "$(mini_pos_code_value "$(jq -r '.supplier_code // 0' <<< "$result")")"
        cli_suppliers__print_field 'Nama supplier' "$(jq -r '.name' <<< "$result")"
    else
        printf 'Gagal menambahkan supplier.\n' >&2
        return 1
    fi
}

cli_suppliers__edit() {
    local id current name contact phone email address notes result
    read -r -p 'ID supplier yang diubah: ' id
    current="$(supplier_detail "$id")" || { printf 'Supplier tidak ditemukan.\n' >&2; return 1; }
    printf '\nKode supplier: %s (otomatis, tidak dapat diubah)\n' "$(mini_pos_code_value "$(jq -r '.supplier_code // 0' <<< "$current")")"
    printf 'Kosongkan input untuk mempertahankan nilai saat ini.\n'
    read -r -p "Nama [$(jq -r '.name' <<< "$current")]: " name; name="${name:-$(jq -r '.name' <<< "$current")}"
    read -r -p 'Kontak: ' contact; contact="${contact:-$(jq -r '.contact_person // ""' <<< "$current")}"
    read -r -p 'Telepon: ' phone; phone="${phone:-$(jq -r '.phone // ""' <<< "$current")}"
    read -r -p 'Email: ' email; email="${email:-$(jq -r '.email // ""' <<< "$current")}"
    read -r -p 'Alamat: ' address; address="${address:-$(jq -r '.address // ""' <<< "$current")}"
    read -r -p 'Catatan: ' notes; notes="${notes:-$(jq -r '.notes // ""' <<< "$current")}"
    if result="$(supplier_update "$id" "$name" "$contact" "$phone" "$email" "$address" "$notes")"; then
        printf 'Supplier berhasil diperbarui. Kode tetap %s.\n' "$(mini_pos_code_value "$(jq -r '.supplier_code // 0' <<< "$result")")"
    else
        printf 'Gagal memperbarui supplier.\n' >&2
        return 1
    fi
}

cli_suppliers__toggle() {
    local id current active label
    read -r -p 'ID supplier: ' id
    current="$(supplier_detail "$id")" || { printf 'Supplier tidak ditemukan.\n' >&2; return 1; }
    active="$(jq -r '.is_active' <<< "$current")"
    if [[ "$active" == 1 ]]; then active=0; label='nonaktifkan'; else active=1; label='aktifkan kembali'; fi
    read -r -p "Konfirmasi $label supplier $(jq -r '.name' <<< "$current")? [y/N]: " answer
    case "$answer" in y|Y|yes|YES) supplier_set_active "$id" "$active" >/dev/null && printf 'Status supplier berhasil diperbarui.\n' ;; *) printf 'Dibatalkan.\n' ;; esac
}

cli_suppliers_menu() {
    local choice search status
    while :; do
        printf '\n==============================================\n'
        printf '                 DATA SUPPLIER\n'
        printf '==============================================\n'
        printf '[1] Lihat supplier aktif\n[2] Cari supplier\n[3] Detail supplier dan riwayat penerimaan\n[4] Tambah supplier\n[5] Edit supplier\n[6] Hapus/nonaktifkan atau aktifkan kembali\n[7] Lihat supplier nonaktif\n[0] Kembali\n'
        printf '==============================================\n'
        read -r -p 'Pilih menu Supplier: ' choice
        case "$choice" in
            1) cli_suppliers__list active || true ;;
            2) read -r -p 'Kode/nama/telepon: ' search; cli_suppliers__list all "$search" || true ;;
            3) cli_suppliers__detail || true ;;
            4) cli_suppliers__create || true ;;
            5) cli_suppliers__edit || true ;;
            6) cli_suppliers__toggle || true ;;
            7) cli_suppliers__list inactive || true ;;
            0) return 0 ;;
            *) printf 'Pilihan tidak dikenal.\n' >&2 ;;
        esac
    done
}
