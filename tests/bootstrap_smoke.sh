#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# The smoke test must work when launched from any current working directory.
source "$ROOT/lib/bootstrap.sh"

required_functions=(
    auth_create_admin auth_verify
    session_create session_load session_destroy
    product_create product_list product_find product_update product_delete
    supplier_list supplier_detail supplier_create supplier_update supplier_set_active
    transaction_create transaction_calculate_total transaction_get_detail
    dashboard_summary history_list history_detail report_daily reports_summary
    db_query db_escape db_transaction db_ping
)

for fn in "${required_functions[@]}"; do
    if ! declare -F "$fn" >/dev/null 2>&1; then
        printf 'FAIL: fungsi %s belum dimuat.\n' "$fn" >&2
        exit 1
    fi
done

source "$ROOT/cli/modules/products.sh"
source "$ROOT/cli/modules/suppliers.sh"
source "$ROOT/cli/modules/inventory.sh"
source "$ROOT/cli/modules/transactions.sh"
source "$ROOT/cli/modules/history.sh"
source "$ROOT/cli/modules/reports.sh"
declare -F cli_products_menu >/dev/null 2>&1 || {
    printf 'FAIL: cli_products_menu belum dimuat.\n' >&2
    exit 1
}
declare -F cli_transactions_menu >/dev/null 2>&1 || {
    printf 'FAIL: cli_transactions_menu belum dimuat.\n' >&2
    exit 1
}
for fn in cli_history_menu cli_reports_menu cli_suppliers_menu cli_inventory_menu; do
    declare -F "$fn" >/dev/null 2>&1 || { printf 'FAIL: %s belum dimuat.\n' "$fn" >&2; exit 1; }
done

printf 'PASS: bootstrap memuat Core, Auth, Session, Products, Suppliers, Inventory, Transactions, History, Reports, Dashboard, dan CLI modules.\n'
