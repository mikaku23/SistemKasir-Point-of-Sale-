#!/bin/bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
source cli/modules/products.sh
[[ "$(mini_pos_format_idr 20000)" == "Rp20.000" ]]
[[ "$(mini_pos_format_idr 1250000)" == "Rp1.250.000" ]]
[[ "$(mini_pos_format_idr 25421.5)" == "Rp25.421,50" ]]
[[ "$(mini_pos_format_idr -600000)" == "-Rp600.000" ]]
printf 'PASS: Indonesian Rupiah formatting uses thousands dots and decimal commas.\n'
sample='[{"id":1,"product_code":"BRG001","name":"Indomie","price":3500,"original_price":3500,"final_price":3500,"promo_percent":null,"stock":10,"min_stock":5,"is_active":1,"is_active_flag":1,"status_label":"Soft-delete"},{"id":2,"product_code":"BRG002","name":"Air","price":4000,"original_price":4000,"final_price":4000,"promo_percent":null,"stock":0,"min_stock":5,"is_active":0,"is_active_flag":0,"status_label":"Aktif"}]'
active_output="$(cli_products__render_array "$sample" active)"
inactive_output="$(cli_products__render_array "$sample" inactive)"
all_output="$(cli_products__render_array "$sample" all)"
grep -q 'Aktif (1)' <<< "$active_output"
grep -q 'Soft-delete (0)' <<< "$inactive_output"
grep -q 'Aktif (1)' <<< "$all_output"
grep -q 'Soft-delete (0)' <<< "$all_output"
product_list() {
  case "$1" in
    active) jq '[.[] | select(.is_active_flag==1)]' <<< "$sample" ;;
    inactive) jq '[.[] | select(.is_active_flag==0)]' <<< "$sample" ;;
    *) printf '%s\n' "$sample" ;;
  esac
}
all_query_output="$(cli_products__list all)"
grep -q 'Indomie.*Aktif (1)' <<< "$all_query_output"
grep -q 'Air.*Soft-delete (0)' <<< "$all_query_output"
printf 'PASS: product all view derives mixed statuses from filtered active/inactive records, ignoring stale labels.\n'

# Verify regression SQL aliases are fully qualified.
grep -q 'active) where="pr.is_active=1 AND pr.starts_at<=NOW() AND pr.ends_at>NOW()"' lib/modules/transactions.sh
grep -q 'SUM(td.subtotal) AS final_total' lib/modules/reports.sh
! grep -q 'AND promo_percent_snapshot>0' lib/modules/reports.sh
printf 'PASS: promo and report SQL ambiguous columns are qualified.\n'

# CLI receipt is rendered only after create and detail lookup.
grep -q 'transaction_get_detail "$transaction_id"' cli/modules/transactions.sh
grep -q 'cli_transactions__print_receipt "$detail"' cli/modules/transactions.sh
grep -q 'mini_pos_format_idr.*jq -r.*total' cli/modules/transactions.sh
grep -q 'batch_sales_revenue_total' cli/modules/reports.sh
grep -q 'reports-batch-reconciliation' web/pages/reports.html
printf 'PASS: receipt fallback and batch reconciliation totals use shared Rupiah/report presentation.\n'
grep -q "'cashier',(SELECT u.username FROM users u WHERE u.id=t.user_id)" lib/modules/transactions.sh
printf 'PASS: CLI post-commit receipt uses persisted transaction snapshots.\n'

# Web receipt uses the read-only history detail route after successful checkout.
grep -q "api.apiRequest('history.detail', { query: { id: sale.id } })" web/assets/js/modules/transactions.js
grep -q 'sale-receipt-dialog' web/pages/transactions.html
grep -q 'is_active_flag' lib/modules/products.sh
grep -q 'COALESCE(products.is_active,0)=1' lib/modules/products.sh
grep -q 'db_check_temp_tables' bin/pos.sh
printf 'PASS: Web receipt loads committed transaction details and supports printing.\n'
printf 'PASS: product JSON includes explicit numeric active flag and CLI checks temp-table privilege at startup.\n'

# Exercise SQL builders with harmless mocked result rows, no database writes.
SQL_CAPTURE="$(mktemp)"
trap 'rm -f "$SQL_CAPTURE"' EXIT
db_query() { printf '%s\n' "$1" >> "$SQL_CAPTURE"; printf '{"id":1,"product_name":"Susu","status":"Aktif"}\n'; }
source lib/modules/transactions.sh
promo_list active >/dev/null
grep -Fq 'WHERE pr.is_active=1 AND pr.starts_at<=NOW() AND pr.ends_at>NOW()' "$SQL_CAPTURE"
printf 'PASS: promo_list active query qualifies promotion status/date columns.\n'

: > "$SQL_CAPTURE"
source lib/modules/reports.sh
reports_summary 2026-12-01 2026-12-17 >/dev/null
grep -Fq 'SUM(td.subtotal) AS final_total' "$SQL_CAPTURE"
printf 'PASS: report promo aggregation qualifies transaction detail subtotal.\n'

source cli/modules/transactions.sh
receipt_sample='{"id":7,"invoice_number":"INV-REGRESSION","created_at":"2026-12-17 12:00:00","cashier":"Admin","subtotal":40000,"discount_total":10000,"tax_percent":"12.00","tax_amount":4800,"total":44800,"paid":50000,"change_amount":5200,"items":[{"product_code":"BRG001","name":"Indomie","quantity":1,"original_unit_price":50000,"unit_price":40000,"promo_percent":"20.00","discount_subtotal":10000,"subtotal":40000}]}'
receipt_output="$(cli_transactions__print_receipt "$receipt_sample")"
grep -q 'INV-REGRESSION' <<< "$receipt_output"
grep -q 'KEMBALIAN' <<< "$receipt_output"
printf 'PASS: CLI receipt formats committed transaction snapshot and change.\n'
