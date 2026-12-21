#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/lib/bootstrap.sh"
source "$ROOT/cli/login.sh"
source "$ROOT/cli/menu.sh"
source "$ROOT/cli/modules/products.sh"

if [[ -f "$ROOT/cli/modules/transactions.sh" ]]; then
    source "$ROOT/cli/modules/transactions.sh"
fi

if [[ -f "$ROOT/cli/modules/history.sh" ]]; then
    source "$ROOT/cli/modules/history.sh"
fi

command -v jq >/dev/null 2>&1 || {
    printf 'jq belum terpasang.\n' >&2
    exit 1
}

db_ping || {
    printf 'Database tidak dapat dihubungi.\n' >&2
    exit 1
}

cli_login || exit 1
cli_main_menu
