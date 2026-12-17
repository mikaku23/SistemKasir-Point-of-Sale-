#!/bin/bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/core/format.sh"
reports_summary() {
    cat <<'JSON'
{"date_from":"2026-12-01","date_to":"2026-12-17","transaction_count":1,"items_sold":20,"gross_sales":1100000,"discount_total":100000,"revenue":1000000,"tax_collected":120000,"payment_total":1120000,"cash_tendered":1200000,"change_returned":80000,"cogs":500000,"gross_profit":500000,"gross_margin_percent":50,"operating_expenses":20000,"inventory_losses":10000,"operating_result":470000,"costing_complete":true,"batch_reconciliation_complete":true,"capital_batch_received_period":1250000,"capital_batch_received_lifetime":2150000,"batch_received_count_period":1,"batch_received_quantity_period":50,"batch_count_lifetime":1,"batch_quantity_received_lifetime":50,"current_inventory_units":30,"current_inventory_value":750000,"batch_sales_revenue_total":1000000,"batch_sales_cogs_total":500000,"batch_gross_profit_total":500000,"batch_profitability":[{"batch_id":10,"product_code":"BRG009","product_name":"Baju","received_at":"2026-12-01 10:00:00","expires_on":"2027-12-01","quantity_received":50,"unit_cost":"25000.000000","initial_batch_value":1250000,"sold_quantity":20,"sales_original":1100000,"promo_discount":100000,"sales_revenue":1000000,"sales_cogs":500000,"gross_profit":500000,"manual_out_quantity":0,"manual_out_cost":0,"expired_quantity":0,"expired_cost":0,"adjustment_down_quantity":0,"adjustment_down_cost":0,"remaining_quantity":30,"remaining_value":750000}],"top_products":[],"tax_breakdown":[],"promo_breakdown":[]}
JSON
}
source "$ROOT/cli/modules/reports.sh"
summary="$(printf '\n\nn\n' | cli_reports_menu)"
grep -q 'KESIMPULAN AKHIR' <<< "$summary"
grep -q 'Modal semua batch (riwayat): Rp2.150.000' <<< "$summary"
grep -q 'LABA KOTOR.*Rp500.000' <<< "$summary"
grep -q 'LABA BERSIH OPERASIONAL.*Rp470.000' <<< "$summary"
if grep -q 'BATCH #10' <<< "$summary"; then
  printf 'FAIL: summary-only CLI should not print batch detail by default.\n' >&2
  exit 1
fi
printf 'PASS: CLI report shows concise financial conclusion first.\n'
detailed="$(printf '\n\ny\n' | cli_reports_menu)"
grep -q 'BATCH #10' <<< "$detailed"
grep -q 'KEUNTUNGAN KOTOR BATCH' <<< "$detailed"
printf 'PASS: CLI report reveals batch detail only when requested.\n'
