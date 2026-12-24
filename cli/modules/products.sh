#!/bin/bash
[[ "${_MINI_POS_CLI_PRODUCTS_LOADED:-0}" == "1" ]] && return 0

if ! declare -F mini_pos_format_idr >/dev/null 2>&1; then
    source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)/lib/core/format.sh"
fi
_MINI_POS_CLI_PRODUCTS_LOADED=1

# MINI MART - Products CLI interface (owner: Bahram)
# This file only handles terminal interaction. Business logic remains in
# lib/modules/products.sh and is shared by CLI and Web/API.

cli_products__render_array() {
    local json="${1:-[]}" status_override="${2:-all}" count
    if ! jq -e 'type == "array"' >/dev/null 2>&1 <<< "$json"; then
        printf 'Respons Products bukan JSON array yang valid.\n' >&2
        return 1
    fi
    count="$(jq 'length' <<< "$json")"
    if [[ "$count" == 0 ]]; then
        printf 'Tidak ada barang yang ditemukan.\n'
        return 0
    fi

    printf '\n%-5s %-11s %-25s %15s %15s %8s %8s %-15s %8s\n' 'ID' 'KODE' 'NAMA BARANG' 'HARGA ASLI' 'HARGA AKHIR' 'STOK' 'MIN' 'STATUS' 'PROMO'
    printf '%s\n' '---------------------------------------------------------------------------------------------------------------'
    while IFS=$'\t' read -r id code name price final_price promo stock min_stock active status_label; do
        local status='Soft-delete (0)' promo_label='-'
        id="$(mini_pos_code_value "$id")"
        code="$(mini_pos_code_value "$code")"
        name="$(mini_pos_code_value "$name")"
        # Numeric is_active_flag is the single source of truth. Do not trust a
        # pre-rendered status_label that may be stale or produced by old code.
        case "$status_override" in
            active) status='Aktif (1)' ;;
            inactive) status='Soft-delete (0)' ;;
            *)
                if [[ "$active" == 1 || "$active" == true || "${active,,}" == 'true' ]]; then
                    status='Aktif (1)'
                else
                    status='Soft-delete (0)'
                fi
                ;;
        esac
        [[ -n "$promo" && "$promo" != null && "$promo" != 0 ]] && promo_label="${promo}%"
        printf '%-5s %-11.11s %-25.25s %15s %15s %8s %8s %-15s %8s\n' \
            "$id" "$code" "$name" "$(mini_pos_format_idr "$price")" "$(mini_pos_format_idr "$final_price")" "$stock" "$min_stock" "$status" "$promo_label"
    done < <(jq -r '.[] | [((.id // 0)|tostring),(if .product_code == null or .product_code == "" then "0" else (.product_code|tostring) end),(if .name == null or .name == "" then "0" else (.name|tostring) end),(.original_price // .price // 0|tostring),(.final_price // .price // 0|tostring),(.promo_percent // 0|tostring),(.stock // 0|tostring),(.min_stock // 0|tostring),((.is_active_flag // .is_active // 0)|tostring),((.status_label // "")|tostring)] | @tsv' <<< "$json")
    printf '\nTotal: %s barang\n' "$count"
}

cli_products__show_one() {
    local json="${1:-}" active price final
    jq -e 'type == "object"' >/dev/null 2>&1 <<< "$json" || { printf 'Data barang tidak valid.\n' >&2; return 1; }
    active="$(jq -r 'if ((.is_active_flag // .is_active) == 1 or (.is_active_flag // .is_active) == true or ((.is_active_flag // .is_active)|tostring) == "1") then "Aktif (1)" else "Soft-delete (0)" end' <<< "$json")"
    price="$(jq -r '.original_price // .price // 0' <<< "$json")"
    final="$(jq -r '.final_price // .price // 0' <<< "$json")"
    printf 'ID           : %s\n' "$(mini_pos_code_value "$(jq -r '.id // 0' <<< "$json")")"
    printf 'Kode Barang  : %s\n' "$(mini_pos_code_value "$(jq -r '.product_code // 0' <<< "$json")")"
    printf 'Nama Barang  : %s\n' "$(mini_pos_code_value "$(jq -r '.name // 0' <<< "$json")")"
    printf 'Harga asli   : %s\n' "$(mini_pos_format_idr "$price")"
    printf 'Harga akhir  : %s\n' "$(mini_pos_format_idr "$final")"
    printf 'Promo        : %s%%\n' "$(jq -r '.promo_percent // 0' <<< "$json")"
    printf 'Stok         : %s\n' "$(jq -r '.stock' <<< "$json")"
    printf 'Stok Minimum : %s\n' "$(jq -r '.min_stock' <<< "$json")"
    printf 'Status       : %s\n' "$active"
    printf 'Dibuat       : %s\n' "$(jq -r '.created_at' <<< "$json")"
}

cli_products__list() {
    local status="${1:-active}" search="${2-}" low_stock="${3:-0}" result active_rows inactive_rows
    if [[ "$status" == all ]]; then
        # Build the combined view from the two authoritative filtered queries.
        # This prevents a stale/mis-serialized status label from marking every
        # row as soft-deleted in the "lihat semua" screen.
        active_rows="$(product_list active "$search" "$low_stock")" || { printf 'Gagal memuat barang aktif.\n' >&2; return 1; }
        inactive_rows="$(product_list inactive "$search" 0)" || { printf 'Gagal memuat barang soft-delete.\n' >&2; return 1; }
        result="$(jq -n --argjson active "$active_rows" --argjson inactive "$inactive_rows" \
          '($active | map(. + {is_active_flag:1,is_active:true,status_label:"Aktif"})) + ($inactive | map(. + {is_active_flag:0,is_active:false,status_label:"Soft-delete"}))')" || return 1
        cli_products__render_array "$result" all
    elif result="$(product_list "$status" "$search" "$low_stock")"; then
        cli_products__render_array "$result" "$status"
    else
        printf 'Gagal menampilkan barang.\n' >&2
        return 1
    fi
}

cli_products__create() {
    local name price min_stock result
    printf '\n========== TAMBAH BARANG =========\n'
    printf 'Kode barang dibuat otomatis oleh sistem dengan format BRG-YY-NNN.\n'
    read -r -p 'Nama barang       : ' name
    read -r -p 'Harga (Rupiah)    : ' price
    read -r -p 'Stok minimum      : ' min_stock

    if result="$(product_create "$name" "$price" "$min_stock")"; then
        printf '\nBarang berhasil ditambahkan. Kode dibuat otomatis; stok awal ditetapkan 0.\n'
        cli_products__show_one "$result"
    else
        printf 'Tambah barang gagal.\n' >&2
        return 1
    fi
}

cli_products__search() {
    local term status result
    printf '\n========== CARI BARANG =========\n'
    read -r -p 'Kode/nama barang : ' term
    read -r -p 'Status [active/inactive/all, default active]: ' status
    status="${status:-active}"
    if result="$(product_find --search "$term" "$status")"; then
        cli_products__render_array "$result" "$status"
    else
        printf 'Pencarian gagal.\n' >&2
        return 1
    fi
}

cli_products__update() {
    local id current name price min_stock input updated
    printf '\n========== UBAH DATA BARANG =========\n'
    read -r -p 'ID barang yang akan diubah: ' id
    if ! current="$(product_find --id "$id")"; then
        printf 'Barang tidak ditemukan atau ID tidak valid.\n' >&2
        return 1
    fi
    printf '\nData saat ini:\n'
    cli_products__show_one "$current"
    name="$(jq -r '.name' <<< "$current")"
    price="$(jq -r '.price' <<< "$current")"
    min_stock="$(jq -r '.min_stock' <<< "$current")"
    printf '\nKode barang %s dibuat otomatis dan tidak dapat diubah. Tekan Enter untuk mempertahankan nilai saat ini.\n' "$(mini_pos_code_value "$(jq -r '.product_code // 0' <<< "$current")")"
    read -r -p "Nama barang [$name]: " input; [[ -n "$input" ]] && name="$input"
    read -r -p "Harga [$price]: " input; [[ -n "$input" ]] && price="$input"
    read -r -p "Stok minimum [$min_stock]: " input; [[ -n "$input" ]] && min_stock="$input"
    if updated="$(product_update "$id" "$name" "$price" "$min_stock")"; then
        printf '\nData barang berhasil diperbarui.\n'
        cli_products__show_one "$updated"
    else
        printf 'Perubahan barang gagal.\n' >&2
        return 1
    fi
}

cli_products__delete() {
    local id current confirm result
    printf '\n========== NONAKTIFKAN BARANG =========\n'
    cli_products__list active || true
    read -r -p 'ID barang yang akan dinonaktifkan: ' id
    if ! current="$(product_find --id "$id")"; then
        printf 'Barang tidak ditemukan atau ID tidak valid.\n' >&2
        return 1
    fi
    printf '\nBarang yang dipilih:\n'
    cli_products__show_one "$current"
    read -r -p 'Yakin menonaktifkan barang ini? [y/N]: ' confirm
    case "$confirm" in
        y|Y|yes|YES)
            if result="$(product_delete "$id")"; then
                printf '\nBarang berhasil dinonaktifkan (soft delete).\n'
                cli_products__show_one "$result"
            else
                printf 'Gagal menonaktifkan barang.\n' >&2
                return 1
            fi
            ;;
        *) printf 'Penghapusan dibatalkan.\n' ;;
    esac
}


cli_products__restore() {
    local inactive id result confirm
    printf '\n========== PULIHKAN BARANG ==========\n'
    if ! inactive="$(product_list inactive)"; then
        printf 'Gagal memuat daftar barang nonaktif.\n' >&2
        return 1
    fi
    printf '\nDaftar barang yang pernah di-soft-delete:\n'
    cli_products__render_array "$inactive" inactive
    [[ "$(jq 'length' <<< "$inactive")" != 0 ]] || return 0
    read -r -p 'Masukkan ID barang yang akan dipulihkan: ' id
    [[ -n "$id" ]] || { printf 'Pemulihan dibatalkan.\n'; return 0; }
    if ! result="$(product_find --id "$id")"; then
        printf 'Barang tidak ditemukan.\n' >&2
        return 1
    fi
    [[ "$(jq -r '.is_active | if . == true or . == 1 then "1" else "0" end' <<< "$result")" == 0 ]] || {
        printf 'Barang tersebut bukan barang nonaktif.\n' >&2; return 1;
    }
    cli_products__show_one "$result"
    read -r -p 'Pulihkan barang ini? [y/N]: ' confirm
    case "$confirm" in
        y|Y|yes|YES)
            if result="$(product_restore "$id")"; then
                printf '\nBarang berhasil dipulihkan dan kembali berstatus Aktif.\n'
                cli_products__show_one "$result"
            else
                printf 'Pemulihan barang gagal.\n' >&2; return 1
            fi
            ;;
        *) printf 'Pemulihan dibatalkan.\n' ;;
    esac
}

cli_products_menu() {
    local choice
    while :; do
        printf '\n==============================================\n'
        printf '             MANAJEMEN BARANG\n'
        printf '==============================================\n'
        printf '[1] Lihat barang aktif\n'
        printf '[2] Tambah barang\n'
        printf '[3] Cari barang\n'
        printf '[4] Ubah data barang\n'
        printf '[5] Nonaktifkan barang (soft delete)\n'
        printf '[6] Pulihkan barang (soft delete)\n'
        printf '[7] Lihat semua barang\n'
        printf '[8] Lihat barang stok menipis\n'
        printf '[0] Kembali ke menu utama\n'
        printf '==============================================\n'
        read -r -p 'Pilih menu Barang: ' choice
        case "$choice" in
            1) cli_products__list active || true ;;
            2) cli_products__create || true ;;
            3) cli_products__search || true ;;
            4) cli_products__update || true ;;
            5) cli_products__delete || true ;;
            6) cli_products__restore || true ;;
            7) cli_products__list all || true ;;
            8) cli_products__list active '' 1 || true ;;
            0) return 0 ;;
            *) printf 'Pilihan tidak dikenal.\n' >&2 ;;
        esac
    done
}
