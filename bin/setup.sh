#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/bootstrap.sh"

for dependency in jq openssl; do
    command -v "$dependency" >/dev/null 2>&1 || {
        printf 'Dependency %s belum terpasang. Install terlebih dahulu.\n' "$dependency" >&2
        exit 1
    }
done

printf '=== MINI MART — Setup Admin awal ===\n'
if ! db_ping; then
    printf 'Koneksi database gagal. Periksa config/database.conf dan MySQL Client.\n' >&2
    exit 1
fi
auth_setup_admin
