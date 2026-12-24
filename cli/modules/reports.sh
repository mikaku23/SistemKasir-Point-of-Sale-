#!/bin/bash
# CLI Reports v3.0: a concise financial conclusion first, optional full detail.
[[ "${_MINI_POS_CLI_REPORTS_LOADED:-0}" == "1" ]] && return 0
if ! declare -F mini_pos_format_idr >/dev/null 2>&1; then
    source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)/lib/core/format.sh"
fi
_MINI_POS_CLI_REPORTS_LOADED=1

cli_reports__money() {
    local key="$1" value
    value="$(jq -r --arg key "$key" '.[$key] // "null"' <<< "$CLI_REPORT_JSON")"
    if [[ "$value" == null ]]; then printf 'Belum lengkap'; else mini_pos_format_idr "$value"; fi
}

cli_reports__integer() {
    local key="$1" value
    value="$(jq -r --arg key "$key" '.[$key] // 0' <<< "$CLI_REPORT_JSON")"
    [[ "$value" =~ ^-?[0-9]+$ ]] || value=0
    printf '%s' "$value"
}

# Consistent, terminal-friendly field renderer for supplier report sections.
# Long supplier names and invoice identifiers wrap below their own labels.
cli_reports__detail_field() {
    local label="${1-}" value="${2-}" width="${3:-42}" first=1 line
    [[ -n "$value" && "$value" != null ]] || value='—'
    while IFS= read -r line; do
        if (( first )); then
            printf '      %-28s : %s\n' "$label" "$line"
            first=0
        else
            printf '      %-28s   %s\n' '' "$line"
        fi
    done < <(printf '%s\n' "$value" | fold -s -w "$width")
}

cli_reports__details() {
    local report="$CLI_REPORT_JSON" supplier_display
    printf '\n============================================================\n'
    printf '                 DETAIL LAPORAN MINI MART\n'
    printf '============================================================\n'

    printf '\nA. RINCIAN MODAL DAN PERGERAKAN BATCH\n'
    printf 'Batch masuk pada periode : %s batch / %s unit\n' "$(cli_reports__integer batch_received_count_period)" "$(cli_reports__integer batch_received_quantity_period)"
    printf 'Modal batch periode ini : %s\n' "$(cli_reports__money capital_batch_received_period)"
    printf 'Seluruh batch tercatat  : %s batch / %s unit masuk\n' "$(cli_reports__integer batch_count_lifetime)" "$(cli_reports__integer batch_quantity_received_lifetime)"
    printf 'Akumulasi modal seluruh batch: %s\n' "$(cli_reports__money capital_batch_received_lifetime)"
    printf 'Catatan: akumulasi modal batch adalah total pembelian stok sepanjang data; bukan angka yang langsung dikurangkan dari penjualan periode ini.\n'

    printf '\nB. RINCIAN KEUNTUNGAN PER BATCH (FEFO)\n'
    if [[ "$(jq '.batch_profitability|length' <<< "$report")" == 0 ]]; then
        printf 'Belum ada batch yang relevan pada periode ini.\n'
    else
        while IFS=$'\t' read -r batch batch_code code name supplier_code supplier_name received expires qty_in unit_cost initial sold original discount sales cogs profit out_qty out_cost expired_qty expired_cost adjust_qty adjust_cost remaining remaining_value; do
            printf '\n%s | %s (%s)\n' "$(mini_pos_code_value "$batch_code")" "$(mini_pos_code_value "$name")" "$(mini_pos_code_value "$code")"
            printf '  Supplier asal          : %s\n' "$(mini_pos_code_pair "$supplier_code" "$supplier_name")"
            printf '  Diterima / kedaluwarsa : %s / %s\n' "$received" "$expires"
            printf '  Modal awal batch       : %s unit x %s = %s\n' "$qty_in" "$(mini_pos_format_idr "$unit_cost")" "$(mini_pos_format_idr "$initial")"
            printf '  Terjual dari batch     : %s unit\n' "$sold"
            printf '  Penjualan harga asli   : %s\n' "$(mini_pos_format_idr "$original")"
            printf '  Potongan promo         : %s\n' "$(mini_pos_format_idr "$discount")"
            printf '  Hasil penjualan bersih : %s\n' "$(mini_pos_format_idr "$sales")"
            printf '  Modal unit terjual/HPP : %s\n' "$(mini_pos_format_idr "$cogs")"
            printf '  KEUNTUNGAN KOTOR BATCH : %s\n' "$(mini_pos_format_idr "$profit")"
            printf '  Keluar non-penjualan   : OUT %s unit (%s); expired %s unit (%s); koreksi turun %s unit (%s)\n' \
              "$out_qty" "$(mini_pos_format_idr "$out_cost")" "$expired_qty" "$(mini_pos_format_idr "$expired_cost")" "$adjust_qty" "$(mini_pos_format_idr "$adjust_cost")"
            printf '  Stok tersisa saat ini  : %s unit; nilai modal %s\n' "$remaining" "$(mini_pos_format_idr "$remaining_value")"
        done < <(jq -r '.batch_profitability[] | [(.batch_id|tostring),(.batch_code // "0"),(.product_code // "0"),(.product_name // "0"),(.supplier_code | if . == null or . == "" then "0" else . end),(if .supplier_name == null or .supplier_name == "" then "Supplier tidak tercatat (batch historis)" else .supplier_name end),.received_at,(.expires_on // "Tanpa expired"),(.quantity_received|tostring),(.unit_cost|tostring),(.initial_batch_value|tostring),(.sold_quantity|tostring),(.sales_original|tostring),(.promo_discount|tostring),(.sales_revenue|tostring),(.sales_cogs|tostring),(.gross_profit|tostring),(.manual_out_quantity|tostring),(.manual_out_cost|tostring),(.expired_quantity|tostring),(.expired_cost|tostring),(.adjustment_down_quantity|tostring),(.adjustment_down_cost|tostring),(.remaining_quantity|tostring),(.remaining_value|tostring)] | @tsv' <<< "$report")
    fi

    printf '\nC. RIWAYAT PENERIMAAN BARANG DARI SUPPLIER\n'
    printf '%s\n' 'Nilai pembelian merupakan nilai perolehan persediaan, bukan beban laba-rugi saat barang masuk.'
    printf '%s\n' 'Daftar ini hanya memuat batch yang memiliki supplier tercatat. Batch historis ditandai pada bagian B.'
    local receipt_count receipt item_index=0 supplier_display receipt_value
    receipt_count="$(jq '.supplier_receipts // [] | length' <<< "$report")"
    if [[ "$receipt_count" == 0 ]]; then
        printf '  Tidak ada penerimaan bersupplier pada periode ini.\n'
    else
        printf '  Total penerimaan tercatat: %s batch\n' "$receipt_count"
        while IFS= read -r receipt; do
            ((item_index+=1))
            supplier_display="$(jq -r '(if .supplier_code == null or .supplier_code == "" then "0" else .supplier_code end) + " — " + (if .supplier_name == null or .supplier_name == "" then "Supplier tidak tercatat" else .supplier_name end)' <<< "$receipt")"
            receipt_value="$(jq -r '.purchase_value // 0' <<< "$receipt")"
            printf '\n  [%02d] PENERIMAAN STOK  |  %s\n' "$item_index" "$(mini_pos_code_value "$(jq -r '.batch_code // 0' <<< "$receipt")")"
            printf '  ------------------------------------------------------------------\n'
            cli_reports__detail_field 'Supplier' "$supplier_display"
            cli_reports__detail_field 'Tanggal diterima' "$(jq -r '.received_at // "—"' <<< "$receipt")"
            cli_reports__detail_field 'Barang' "$(mini_pos_code_value "$(jq -r '.product_name // 0' <<< "$receipt")")"
            cli_reports__detail_field 'Kode barang' "$(mini_pos_code_value "$(jq -r '.product_code // 0' <<< "$receipt")")"
            cli_reports__detail_field 'Jumlah diterima' "$(jq -r '.quantity_received // 0' <<< "$receipt") unit"
            cli_reports__detail_field 'Harga beli per unit' "$(mini_pos_format_idr "$(jq -r '.unit_cost // 0' <<< "$receipt")")"
            cli_reports__detail_field 'Nilai pembelian' "$(mini_pos_format_idr "$receipt_value")"
            cli_reports__detail_field 'Kedaluwarsa' "$(jq -r '.expires_on // "Tanpa kedaluwarsa"' <<< "$receipt")"
            cli_reports__detail_field 'Petugas penerima' "$(jq -r '.received_by // "—"' <<< "$receipt")"
            printf '  ------------------------------------------------------------------\n'
        done < <(jq -c '.supplier_receipts[]?' <<< "$report")
    fi

    printf '\nD. ASAL SUPPLIER PADA PENJUALAN (ALOKASI FEFO)\n'
    printf '%s\n' 'Supplier ditelusuri dari batch yang benar-benar digunakan oleh setiap invoice.'
    printf '%s\n' 'Satu invoice dapat memiliki beberapa alokasi jika barang berasal dari batch berbeda.'
    local trace_count trace supplier_source
    trace_count="$(jq '.supplier_sales_trace // [] | length' <<< "$report")"
    if [[ "$trace_count" == 0 ]]; then
        printf '  Belum ada alokasi penjualan dari batch pada periode ini.\n'
    else
        printf '  Total alokasi batch pada transaksi: %s\n' "$trace_count"
        item_index=0
        while IFS= read -r trace; do
            ((item_index+=1))
            supplier_source="$(jq -r '(if .supplier_code == null or .supplier_code == "" then "0" else .supplier_code end) + " — " + (if .supplier_name == null or .supplier_name == "" then "Supplier tidak tercatat (batch historis)" else .supplier_name end)' <<< "$trace")"
            printf '\n  [%02d] ALOKASI PENJUALAN  |  INVOICE %s\n' "$item_index" "$(mini_pos_code_value "$(jq -r '.invoice_number // 0' <<< "$trace")")"
            printf '  ------------------------------------------------------------------\n'
            cli_reports__detail_field 'Waktu transaksi' "$(jq -r '.sold_at // "—"' <<< "$trace")"
            cli_reports__detail_field 'Supplier asal' "$supplier_source"
            cli_reports__detail_field 'Batch persediaan' "$(mini_pos_code_value "$(jq -r '.batch_code // 0' <<< "$trace")")"
            cli_reports__detail_field 'Barang' "$(mini_pos_code_value "$(jq -r '.product_name // 0' <<< "$trace")")"
            cli_reports__detail_field 'Kode barang' "$(mini_pos_code_value "$(jq -r '.product_code // 0' <<< "$trace")")"
            cli_reports__detail_field 'Jumlah terjual dari batch' "$(jq -r '.quantity // 0' <<< "$trace") unit"
            cli_reports__detail_field 'Harga jual bersih per unit' "$(mini_pos_format_idr "$(jq -r '.sales_unit_price // 0' <<< "$trace")")"
            cli_reports__detail_field 'Penjualan teralokasi' "$(mini_pos_format_idr "$(jq -r '.allocated_revenue // 0' <<< "$trace")")"
            cli_reports__detail_field 'HPP alokasi' "$(mini_pos_format_idr "$(jq -r '.allocated_cogs // 0' <<< "$trace")")"
            cli_reports__detail_field 'Laba kotor alokasi' "$(mini_pos_format_idr "$(jq -r '.allocated_gross_profit // 0' <<< "$trace")")"
            printf '  ------------------------------------------------------------------\n'
        done < <(jq -c '.supplier_sales_trace[]?' <<< "$report")
    fi

    printf '\nE. REKONSILIASI HASIL BATCH\n' 
    printf 'Penjualan bersih dari batch : %s\n' "$(mini_pos_format_idr "$(jq -r '.batch_sales_revenue_total // 0' <<< "$report")")"
    printf 'HPP aktual batch terjual    : %s\n' "$(mini_pos_format_idr "$(jq -r '.batch_sales_cogs_total // 0' <<< "$report")")"
    printf 'Keuntungan kotor batch      : %s\n' "$(mini_pos_format_idr "$(jq -r '.batch_gross_profit_total // 0' <<< "$report")")"
    if [[ "$(jq -r '.batch_reconciliation_complete' <<< "$report")" == true ]]; then
        printf 'Status                      : COCOK dengan penjualan bersih dan HPP laporan.\n'
    else
        printf 'Status                      : BELUM LENGKAP / BELUM COCOK. Periksa alokasi FEFO atau transaksi lama.\n'
    fi

    printf '\nF. PRODUK TERLARIS\n'
    while IFS=$'\t' read -r name qty revenue cogs profit; do
        if [[ "$cogs" == null || "$profit" == null ]]; then
            printf '  %-24s %s unit | Penjualan %s | HPP belum lengkap\n' "$name" "$qty" "$(mini_pos_format_idr "$revenue")"
        else
            printf '  %-24s %s unit | Penjualan %s | HPP %s | Laba %s\n' "$name" "$qty" "$(mini_pos_format_idr "$revenue")" "$(mini_pos_format_idr "$cogs")" "$(mini_pos_format_idr "$profit")"
        fi
    done < <(jq -r '.top_products[]? | [(.product_name|tostring),(.quantity|tostring),(.revenue|tostring),(.cogs|tostring),(.gross_profit|tostring)] | @tsv' <<< "$report")

    printf '\nG. RINCIAN PPN PER TARIF (BUKAN PENDAPATAN TOKO)\n'
    while IFS=$'\t' read -r rate tx_count basis tax payment; do
        printf '  PPN %-6s | %s transaksi | Dasar %s | PPN %s | Tagihan %s\n' \
          "$rate%" "$tx_count" "$(mini_pos_format_idr "$basis")" "$(mini_pos_format_idr "$tax")" "$(mini_pos_format_idr "$payment")"
    done < <(jq -r '.tax_breakdown[]? | [(.tax_percent|tostring),(.transaction_count|tostring),(.tax_base|tostring),(.tax_amount|tostring),(.payment_total|tostring)] | @tsv' <<< "$report")

    printf '\nH. RINCIAN PROMO\n'
    while IFS=$'\t' read -r name percent qty original discount final; do
        printf '  %-22s diskon %s%% | %s unit | Asli %s | Potongan %s | Bersih %s\n' \
          "$name" "$percent" "$qty" "$(mini_pos_format_idr "$original")" "$(mini_pos_format_idr "$discount")" "$(mini_pos_format_idr "$final")"
    done < <(jq -r '.promo_breakdown[]? | [(.product_name|tostring),(.promo_percent|tostring),(.quantity|tostring),(.original_total|tostring),(.discount_total|tostring),(.final_total|tostring)] | @tsv' <<< "$report")
}

cli_reports_menu() {
    local from to report result_value
    printf '\n============================================================\n'
    printf '                 LAPORAN KEUANGAN MINI MART\n'
    printf '============================================================\n'
    read -r -p "Tanggal awal [$(date +%Y-%m-01)]: " from; from="${from:-$(date +%Y-%m-01)}"
    read -r -p "Tanggal akhir [$(date +%F)]: " to; to="${to:-$(date +%F)}"
    if ! report="$(reports_summary "$from" "$to")"; then
        printf 'Laporan gagal dihitung. Periksa rentang tanggal dan koneksi database.\n' >&2
        return 1
    fi
    CLI_REPORT_JSON="$report"

    printf '\n====================== KESIMPULAN ======================\n'
    printf 'Periode                  : %s s.d. %s\n' "$(jq -r '.date_from' <<< "$report")" "$(jq -r '.date_to' <<< "$report")"
    printf 'Jumlah transaksi         : %s transaksi\n' "$(cli_reports__integer transaction_count)"
    printf 'Stok terjual pada periode: %s unit\n' "$(cli_reports__integer items_sold)"
    printf 'Stok tersedia saat ini   : %s unit\n' "$(cli_reports__integer current_inventory_units)"
    printf '\nMODAL DAN PERSEDIAAN\n'
    printf 'Modal semua batch (riwayat): %s\n' "$(cli_reports__money capital_batch_received_lifetime)"
    printf 'Modal batch masuk periode : %s\n' "$(cli_reports__money capital_batch_received_period)"
    printf 'Nilai modal stok tersisa  : %s\n' "$(cli_reports__money current_inventory_value)"

    printf '\nHASIL PENJUALAN\n'
    printf 'Penjualan sebelum promo : %s\n' "$(cli_reports__money gross_sales)"
    printf 'Potongan promo          : %s\n' "$(cli_reports__money discount_total)"
    printf 'HASIL PENJUALAN BERSIH  : %s  (harga akhir x qty; sebelum PPN)\n' "$(cli_reports__money revenue)"
    printf 'Hasil penjualan per batch: %s\n' "$(mini_pos_format_idr "$(jq -r '.batch_sales_revenue_total // 0' <<< "$report")")"
    printf 'PPN dibayar pelanggan   : %s  (bukan pendapatan toko)\n' "$(cli_reports__money tax_collected)"
    printf 'Total tagihan pelanggan : %s\n' "$(cli_reports__money payment_total)"

    printf '\nKEUNTUNGAN DAN LABA\n'
    printf 'Modal batch yang terjual / HPP: %s\n' "$(cli_reports__money cogs)"
    printf 'LABA KOTOR               : %s  (penjualan bersih - HPP terjual)\n' "$(cli_reports__money gross_profit)"
    printf 'Beban stok non-penjualan : %s  (OUT + expired + koreksi turun)\n' "$(cli_reports__money inventory_losses)"
    printf 'Beban operasional tercatat: %s\n' "$(cli_reports__money operating_expenses)"
    printf 'LABA BERSIH OPERASIONAL  : %s\n' "$(cli_reports__money operating_result)"

    printf '\n====================== KESIMPULAN AKHIR ======================\n'
    if [[ "$(jq -r '.costing_complete and .batch_reconciliation_complete' <<< "$report")" != true || "$(jq -r '.gross_profit == null or .operating_result == null' <<< "$report")" == true ]]; then
        printf 'Status: BELUM DAPAT DIPASTIKAN. Ada HPP/alokasi batch yang belum lengkap atau belum cocok.\n'
    else
        result_value="$(jq -r '.operating_result' <<< "$report")"
        if [[ "$result_value" =~ ^-?[0-9]+([.][0-9]+)?$ ]] && awk -v v="$result_value" 'BEGIN{exit !(v>0)}'; then
            printf 'Status: LABA. Hasil operasional tercatat sebesar %s.\n' "$(cli_reports__money operating_result)"
        elif [[ "$result_value" =~ ^-?[0-9]+([.][0-9]+)?$ ]] && awk -v v="$result_value" 'BEGIN{exit !(v<0)}'; then
            printf 'Status: RUGI. Hasil operasional tercatat sebesar %s.\n' "$(cli_reports__money operating_result)"
        else
            printf 'Status: IMPAS. Hasil operasional tercatat Rp0.\n'
        fi
    fi
    printf 'Rumus: laba kotor = penjualan bersih setelah promo - HPP batch yang benar-benar terjual.\n'
    printf 'Laba bersih operasional tercatat = laba kotor - beban stok non-penjualan - beban operasional.\n'
    printf 'Modal seluruh batch tidak dikurangkan sekaligus: stok yang belum terjual tetap menjadi persediaan/aset.\n'
    printf 'PPN dipisahkan karena merupakan pungutan dari pembeli, bukan omzet/laba toko.\n'

    read -r -p $'\nTampilkan rincian batch, produk, promo, dan PPN? [y/N]: ' detail_choice
    case "${detail_choice,,}" in y|ya) cli_reports__details ;; esac
    printf '\nLaporan ini adalah ringkasan manajerial dari biaya yang dicatat di MINI MART, bukan laporan audit/pajak lengkap.\n'
    unset CLI_REPORT_JSON
}
