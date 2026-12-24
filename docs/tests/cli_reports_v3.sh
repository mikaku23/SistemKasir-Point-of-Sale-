#!/bin/bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/core/format.sh"
reports_summary() {
    cat <<'JSON'
{"date_from":"2026-12-01","date_to":"2026-12-17","transaction_count":1,"items_sold":20,"gross_sales":1100000,"discount_total":100000,"revenue":1000000,"tax_collected":120000,"payment_total":1120000,"cash_tendered":1200000,"change_returned":80000,"cogs":500000,"gross_profit":500000,"gross_margin_percent":50,"operating_expenses":20000,"inventory_losses":10000,"operating_result":470000,"costing_complete":true,"batch_reconciliation_complete":true,"capital_batch_received_period":1250000,"capital_batch_received_lifetime":2150000,"batch_received_count_period":1,"batch_received_quantity_period":50,"batch_count_lifetime":1,"batch_quantity_received_lifetime":50,"current_inventory_units":30,"current_inventory_value":750000,"batch_sales_revenue_total":1000000,"batch_sales_cogs_total":500000,"batch_gross_profit_total":500000,"batch_profitability":[{"batch_id":10,"batch_code":"BATCH-0010-009-007-261201","product_code":"BRG009","product_name":"Baju","supplier_id":7,"supplier_code":"SUP-007","supplier_name":"Pemasok Sentosa","received_at":"2026-12-01 10:00:00","expires_on":"2027-12-01","quantity_received":50,"unit_cost":"25000.000000","initial_batch_value":1250000,"sold_quantity":20,"sales_original":1100000,"promo_discount":100000,"sales_revenue":1000000,"sales_cogs":500000,"gross_profit":500000,"manual_out_quantity":0,"manual_out_cost":0,"expired_quantity":0,"expired_cost":0,"adjustment_down_quantity":0,"adjustment_down_cost":0,"remaining_quantity":30,"remaining_value":750000}],"supplier_receipts":[{"batch_id":10,"batch_code":"BATCH-0010-009-007-261201","supplier_id":7,"supplier_code":"SUP-007","supplier_name":"Pemasok Sentosa","product_code":"BRG009","product_name":"Baju","received_at":"2026-12-01 10:00:00","quantity_received":50,"unit_cost":"25000","purchase_value":1250000,"expires_on":"2027-12-01","received_by":"admin"}],"supplier_sales_trace":[{"invoice_number":"INV-001","sold_at":"2026-12-10 12:00:00","supplier_id":7,"supplier_code":"SUP-007","supplier_name":"Pemasok Sentosa","batch_id":10,"batch_code":"BATCH-0010-009-007-261201","product_code":"BRG009","product_name":"Baju","quantity":20,"sales_unit_price":50000,"allocated_revenue":1000000,"unit_cost":"25000","allocated_cogs":500000,"allocated_gross_profit":500000}],"top_products":[],"tax_breakdown":[],"promo_breakdown":[]}
JSON
}
source "$ROOT/cli/modules/reports.sh"
summary="$(printf '\n\nn\n' | cli_reports_menu)"
grep -q 'KESIMPULAN AKHIR' <<< "$summary"
grep -q 'Modal semua batch (riwayat): Rp2.150.000' <<< "$summary"
grep -q 'LABA KOTOR.*Rp500.000' <<< "$summary"
grep -q 'LABA BERSIH OPERASIONAL.*Rp470.000' <<< "$summary"
if grep -q 'BATCH-0010-009-007-261201' <<< "$summary"; then
  printf 'FAIL: summary-only CLI should not print batch detail by default.\n' >&2
  exit 1
fi
printf 'PASS: CLI report shows concise financial conclusion first.\n'
detailed="$(printf '\n\ny\n' | cli_reports_menu)"
grep -q 'BATCH-0010-009-007-261201' <<< "$detailed"
grep -q 'KEUNTUNGAN KOTOR BATCH' <<< "$detailed"
grep -q 'Supplier asal.*SUP-007' <<< "$detailed"
grep -q 'RIWAYAT PENERIMAAN BARANG DARI SUPPLIER' <<< "$detailed"
grep -q 'PENERIMAAN STOK.*BATCH-0010-009-007-261201' <<< "$detailed"
grep -q 'Nilai pembelian.*Rp1.250.000' <<< "$detailed"
grep -q 'Pemasok Sentosa' <<< "$detailed"
grep -q 'ASAL SUPPLIER PADA PENJUALAN (ALOKASI FEFO)' <<< "$detailed"
grep -q 'INV-001' <<< "$detailed"
grep -q 'ALOKASI PENJUALAN.*INVOICE INV-001' <<< "$detailed"
grep -q 'HPP alokasi.*Rp500.000' <<< "$detailed"
printf 'PASS: CLI report reveals batch detail only when requested.\n'
