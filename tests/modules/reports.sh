#!/bin/bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
LOG_FILE="$(mktemp)"
trap 'rm -f "$LOG_FILE"' EXIT
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$1"; }
db_query() { printf '%s\n' "$1" > "$LOG_FILE"; if [[ "$1" == 'SELECT CURRENT_DATE();' ]]; then printf '2026-12-16'; else printf '{"revenue":100000,"discount_total":5000,"tax_collected":10500,"payment_total":110500,"cogs":60000,"gross_profit":40000,"operating_expenses":5000,"inventory_losses":2000,"operating_result":33000,"costing_complete":1,"sales_costing_complete":1,"inventory_costing_complete":1,"transaction_count":2,"items_sold":4,"capital_batch_received_period":650000,"capital_batch_received_lifetime":2150000,"batch_received_count_period":1,"batch_received_quantity_period":10,"batch_count_lifetime":2,"batch_quantity_received_lifetime":35,"batch_profitability":[{"initial_batch_value":200000,"sold_quantity":2,"remaining_quantity":3,"remaining_value":120000,"sales_revenue":100000,"sales_cogs":60000,"gross_profit":40000,"supplier_id":1,"supplier_code":"SUP-001","supplier_name":"Pemasok Contoh"}],"supplier_receipts":[{"batch_id":10,"supplier_id":1,"supplier_code":"SUP-001","supplier_name":"Pemasok Contoh","product_code":"BRG001","product_name":"Indomie Goreng","quantity_received":10,"unit_cost":"2500","purchase_value":25000}],"supplier_sales_trace":[{"invoice_number":"INV-001","supplier_id":1,"supplier_code":"SUP-001","supplier_name":"Pemasok Contoh","batch_id":10,"product_code":"BRG001","product_name":"Indomie Goreng","quantity":2,"allocated_cogs":5000,"allocated_revenue":7000,"allocated_gross_profit":2000}],"tax_breakdown":[],"promo_breakdown":[],"by_day":[],"top_products":[]}'; fi; }
source "$ROOT/lib/modules/reports.sh"
result="$(reports_summary 2026-12-01 2026-12-16)" || fail 'Valid report range should succeed'
jq -e '.revenue == 100000 and .discount_total == 5000 and .tax_collected == 10500 and .payment_total == 110500 and .gross_profit == 40000 and .operating_result == 33000 and .costing_complete == true and .batch_gross_profit_total == 40000 and .batch_reconciliation_complete == true and .capital_batch_received_period == 650000 and .capital_batch_received_lifetime == 2150000 and .batch_sold_quantity_total == 2 and .batch_remaining_quantity_total == 3 and .batch_remaining_value_total == 120000 and .batch_initial_capital_report_total == 200000 and .net_operating_profit == 33000' >/dev/null <<< "$result" || fail 'Report JSON contract invalid'
grep -q 'd.cost_subtotal IS NULL' "$LOG_FILE" || fail 'Report must detect missing sale HPP'
grep -q 'smc.cost_total IS NULL' "$LOG_FILE" || fail 'Report must detect missing non-sale stock cost'
grep -q "movement_type IN ('OUT','EXPIRED')" "$LOG_FILE" || fail 'Report must account for manual OUT and expired stock, but not SALE'
grep -q 'stock_movement_batch_details bdc' "$LOG_FILE" || fail 'Report must validate exact per-batch allocation quantities'
grep -Fq 'SUM(bd.quantity*td.unit_price) AS sales_revenue' "$LOG_FILE" || fail 'Batch revenue must use final transaction price snapshot times quantity allocated from that batch'
grep -Fq 'SUM(bd.cost_total) AS sales_cogs' "$LOG_FILE" || fail 'Batch COGS must use exact allocated batch costs'
grep -Fq "'supplier_receipts'" "$LOG_FILE" || fail 'Report details must include supplier purchase receipts'
grep -Fq 'ib.supplier_id IS NOT NULL' "$LOG_FILE" || fail 'Supplier purchase register must exclude legacy batches without a recorded supplier'
grep -Fq "'supplier_sales_trace'" "$LOG_FILE" || fail 'Report details must trace suppliers consumed by customer transactions'
grep -Fq 'LEFT JOIN suppliers s ON s.id=ib.supplier_id' "$LOG_FILE" || fail 'Supplier trace must join supplier identity from received batches'
grep -Fq 'ROUND(td.unit_price*bd.quantity,0)-bd.cost_total AS allocated_gross_profit' "$LOG_FILE" || fail 'Supplier sales trace must calculate allocated gross profit from exact batch HPP'
grep -Fq 'SUM(ROUND(brp.quantity_received*brp.unit_cost,0))' "$LOG_FILE" || fail 'Period capital must sum initial cost of batches received in the selected period'
grep -Fq 'SUM(ROUND(bcl.quantity_received*bcl.unit_cost,0))' "$LOG_FILE" || fail 'Lifetime capital must sum initial cost of all recorded batches'
grep -Fq 'sales_revenue_total == (.revenue // 0)' lib/modules/reports.sh || fail 'Batch sales revenue must reconcile to period revenue'
grep -q 'is_voided=0' "$LOG_FILE" || fail 'Voided expenses must be excluded'
pass 'Reports aggregate revenue, HPP, expenses and stock reductions without double-counting SALE'
jq -e '.supplier_receipts[0].supplier_name == "Pemasok Contoh" and .supplier_receipts[0].purchase_value == 25000 and .supplier_sales_trace[0].invoice_number == "INV-001" and .supplier_sales_trace[0].allocated_cogs == 5000' >/dev/null <<< "$result" || fail 'Supplier purchase and sale provenance JSON contract invalid'
pass 'Reports expose supplier purchases separately and trace supplier origin through FEFO sale allocations'
daily="$(report_daily 2026-12-16)" || fail 'Canonical report_daily should succeed'
jq -e '.date == "2026-12-16" and .sales_total == 100000 and .items_sold == 4 and .transaction_count == 2' >/dev/null <<< "$daily" || fail 'Canonical report_daily contract invalid'
pass 'report_daily follows the shared team contract and returns date, sales_total, transaction_count, items_sold'
if reports_summary 2026-02-30 2026-03-01 >/dev/null 2>&1; then fail 'Invalid report date must be rejected'; fi
if reports_summary 2026-12-20 2026-12-01 >/dev/null 2>&1; then fail 'Reversed report range must be rejected'; fi
pass 'Reports rejects invalid and reversed dates'
db_query() { return 1; }
if reports_summary 2026-12-01 2026-12-16 >/dev/null 2>&1; then fail 'Database failures must be propagated'; fi
pass 'Reports propagates database errors'
printf 'PASS: seluruh pengujian Reports selesai.\n'
