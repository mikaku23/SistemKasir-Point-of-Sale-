#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

shopt -s nullglob
files=(
    bin/*.sh cli/*.sh cli/modules/*.sh
    lib/*.sh lib/core/*.sh lib/modules/*.sh lib/api/*.sh lib/api/routes/*.sh
    cgi-bin/*.cgi tests/*.sh tests/modules/*.sh
)
for file in "${files[@]}"; do
    [[ -s "$file" ]] || continue
    bash -n "$file"
done

bash tests/bootstrap_smoke.sh
bash tests/cli_branding_v6_7_1.sh
bash tests/modules/core.sh
bash tests/modules/products.sh
bash tests/modules/suppliers.sh
bash tests/modules/inventory.sh
bash tests/modules/transactions.sh
bash tests/cli_transaction_payment_retry.sh
bash tests/cli_transaction_quantity_stock_retry.sh
bash tests/modules/history.sh
bash tests/modules/reports.sh
bash tests/cli_reports_v3.sh
bash tests/cli_reports_legacy_supplier.sh
bash tests/cli_suppliers_output.sh
bash tests/cli_inventory_history_v6.sh
bash tests/code_formats_v6.sh
bash tests/display_zero_v6_1.sh
bash tests/modules/dashboard.sh
bash tests/cli_regressions.sh
bash tests/api_router.sh
bash tests/api_inventory.sh
bash tests/api_inventory_batch_directory.sh
bash tests/api_suppliers.sh
bash tests/api_transactions.sh
bash tests/api_history_reports.sh
bash tests/api_module_routes.sh
bash tests/cgi_smoke.sh

if command -v node >/dev/null 2>&1; then
    node --check web/assets/js/format.js
    node --check web/assets/js/api.js
    node --check web/assets/js/app.js
    node --check web/assets/js/app.js
    node --check web/assets/js/modules/dashboard.js
    node --check web/assets/js/modules/inventory.js
    node --check web/assets/js/modules/suppliers.js
    node --check web/assets/js/modules/products.js
    node --check web/assets/js/modules/transactions.js
    node --check web/assets/js/modules/history.js
    node --check web/assets/js/modules/reports.js
    node --check web/assets/js/modules/products.js
    node --check web/assets/js/modules/transactions.js
    node tests/js/format.test.cjs
    node tests/js/api-client.test.cjs
    node tests/js/inventory-ui.test.cjs
    node tests/js/reports-ui.test.cjs
    node tests/js/v4-ui.test.cjs
    node tests/js/v4.1-ui.test.cjs
    node tests/js/v4.3-ui.test.cjs
    node tests/js/v4.4-theme.test.cjs
    node tests/js/v4.6-inventory-spacing.test.cjs
    node tests/js/v5-suppliers.test.cjs
    node tests/js/v5.3-report-supplier.test.cjs
    node tests/js/v6.6-gui.test.cjs
    node tests/js/v6.7-gui.test.cjs
    node tests/js/receipt-pdf.test.cjs
else
    printf 'SKIP: Node.js tidak tersedia; JavaScript checks tidak dijalankan.\n'
fi

for executable in cgi-bin/api.cgi bin/pos.sh bin/setup.sh; do
    [[ -x "$ROOT/$executable" ]] || { printf 'FAIL: %s harus executable\n' "$executable" >&2; exit 1; }
done
printf 'PASS: CGI dan shell entry points memiliki permission executable.\n'

printf 'PASS: seluruh smoke test statis dan terisolasi selesai.\n'
