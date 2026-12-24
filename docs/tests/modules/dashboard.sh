#!/bin/bash
# Dashboard query contract tests. No live DB is touched.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$1"; }

TEST_DB_FAIL=0
TEST_SQL_LOG="$(mktemp)"
trap 'rm -f "$TEST_SQL_LOG"' EXIT
TEST_RESULT='{"active_products":3,"transactions_today":2,"sales_today":50000,"low_stock_products":1,"sales_costing_complete_today":1,"inventory_costing_complete_today":0,"costing_complete_today":0,"cogs_today":30000,"gross_profit_today":20000,"operating_expenses_today":5000,"inventory_losses_today":null,"net_operating_profit_today":null,"generated_at":"2026-12-02 19:00:00"}'
db_query() {
    printf '%s\n' "$1" > "$TEST_SQL_LOG"
    (( TEST_DB_FAIL == 0 )) || return 1
    printf '%s\n' "$TEST_RESULT"
}
source "$ROOT/lib/modules/dashboard.sh"
summary="$(dashboard_summary)" || fail 'Dashboard summary should succeed with DB response'
jq -e '.sales_today == 50000 and .cogs_today == 30000 and .gross_profit_today == 20000 and .inventory_losses_today == null and .net_operating_profit_today == null' >/dev/null <<< "$summary" || fail 'Dashboard must keep sales gross profit separate from unvalued non-sale stock reduction'
grep -q 'FROM transaction_details d WHERE d.transaction_id=t.id' "$TEST_SQL_LOG" || fail 'A sale with no details must mark sales costing incomplete'
grep -q "sm.movement_type='OUT'" "$TEST_SQL_LOG" || fail 'Inventory costing must account for non-sale OUT movement'
grep -q "sm.movement_type='ADJUSTMENT' AND sm.stock_after < sm.stock_before" "$TEST_SQL_LOG" || fail 'Inventory costing must account for downward adjustment'
pass 'Dashboard separates sales HPP/gross profit from inventory usage and blocks incomplete operating result'

TEST_DB_FAIL=1
if dashboard_summary >/dev/null 2>&1; then fail 'Dashboard must surface database errors'; fi
pass 'Dashboard propagates database failures'
printf 'PASS: seluruh pengujian terisolasi Dashboard selesai.\n'
