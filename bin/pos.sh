#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/bootstrap.sh"
source "$ROOT/cli/login.sh"
source "$ROOT/cli/menu.sh"
source "$ROOT/cli/modules/products.sh"
source "$ROOT/cli/modules/suppliers.sh"
source "$ROOT/cli/modules/inventory.sh"
source "$ROOT/cli/modules/history.sh"
source "$ROOT/cli/modules/reports.sh"

# Optional transaction CLI is loaded only when its file exists.
if [[ -f "$ROOT/cli/modules/transactions.sh" ]]; then
    source "$ROOT/cli/modules/transactions.sh"
fi

for dependency in jq openssl; do
    command -v "$dependency" >/dev/null 2>&1 || { printf 'Dependency %s belum terpasang. Install terlebih dahulu.\n' "$dependency" >&2; exit 1; }
done
db_ping || { printf 'Database tidak dapat dihubungi. Periksa config/database.conf dan MySQL Client.\n' >&2; exit 1; }
db_check_temp_tables || { printf 'Hak akses database belum lengkap. Perbaiki GRANT sebelum menggunakan fitur stok keluar/checkout.\n' >&2; exit 1; }
cli_login || exit 1
# Remove unexpired batch quantities on the day after their expiry date; audit each removal.
if declare -F inventory_expire_due >/dev/null 2>&1; then
    expired_count="$(inventory_expire_due "$CLI_USER_ID" 2>/dev/null || printf 0)"
    if [[ "$expired_count" =~ ^[0-9]+$ ]] && (( expired_count > 0 )); then printf '\nPemberitahuan: %s barang memiliki batch kedaluwarsa; stok tersisa telah dikeluarkan otomatis.\n' "$expired_count"; fi
fi
cli_main_menu
