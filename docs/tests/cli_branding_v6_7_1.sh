#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$ROOT"

[[ "$(tr -d '\r\n' < VERSION)" == '6.7.1' ]] || { echo 'FAIL: VERSION harus 6.7.1' >&2; exit 1; }

required_files=(
  cli/menu.sh
  cli/modules/transactions.sh
  cli/modules/reports.sh
  bin/setup.sh
  bin/expire-stock.sh
  bin/upgrade-db-v3.sh
  bin/upgrade-db-v5.sh
  bin/upgrade-db-v6.sh
)
for file in "${required_files[@]}"; do
  [[ -s "$file" ]] || { echo "FAIL: file tidak ditemukan: $file" >&2; exit 1; }
  if grep -q 'MINI POS' "$file"; then
    echo "FAIL: branding lama masih ada pada $file" >&2
    exit 1
  fi
done

grep -q 'MINI MART' cli/menu.sh
grep -q 'MINI MART' cli/modules/transactions.sh
grep -q 'MINI MART' cli/modules/reports.sh
# Internal compatibility symbols and deployment paths must remain untouched.
grep -q 'MINI_POS_ROOT' lib/bootstrap.sh
grep -q 'mini_pos' config/database.conf.example
grep -q 'mini-pos.local' deploy/apache/mini-pos.conf.example

echo 'PASS: CLI branding MINI MART and legacy technical identifiers preserved.'
