#!/bin/bash
# MINI POS v2 transaction tests. SQL is mocked; no real sale or database mutation occurs.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/lib/core/validation.sh"
fail(){ printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass(){ printf 'PASS: %s\n' "$1"; }
expect_rc(){ local expected="$1" label="$2" actual; shift 2; if "$@" >/dev/null 2>&1; then fail "$label (expected rc $expected, got 0)"; else actual=$?; fi; [[ "$actual" == "$expected" ]] || fail "$label (expected rc $expected, got $actual)"; pass "$label"; }
TEST_SQL_LOG="$(mktemp)"; trap 'rm -f "$TEST_SQL_LOG"' EXIT
TEST_QUERY_FAIL=0 TEST_TX_FAIL=0
TEST_QUERY_RESULT='{"subtotal":10000,"discount_total":0,"tax_setting_id":null,"tax_percent":0,"tax_amount":0,"total":10000,"items_found":1,"items_requested":1,"items_priced":1,"items_in_stock":1,"items_costed":1,"items_balance_ok":1,"is_ready":true,"items":[]}'
TEST_DETAIL_RESULT='{"id":42,"invoice_number":"INV-TEST","subtotal":10000,"discount_total":0,"tax_percent":"0.00","tax_amount":0,"total":10000,"paid":20000,"change_amount":10000,"items":[]}'
TEST_TX_RESULT='{"ok":true,"id":42,"invoice_number":"INV-TEST","subtotal":10000,"discount_total":0,"tax_percent":0,"tax_amount":0,"total":10000,"paid":20000,"change_amount":10000,"cost_total":6000}'
TEST_VERIFIED_RESULT='{"ok":true,"id":42,"invoice_number":"INV-TEST","subtotal":10000,"discount_total":0,"tax_percent":"0.00","tax_amount":0,"total":10000,"paid":20000,"change_amount":10000,"cost_total":6000,"created_at":"2026-12-17 12:00:00"}'
db_escape(){ local v="${1-}"; v="${v//\\/\\\\}"; v="${v//\'/\\\'}"; printf '%s' "$v"; }
db_query(){
  local sql="$1"; printf '%s\n' "$sql" >> "$TEST_SQL_LOG"
  [[ "$TEST_QUERY_FAIL" == 0 ]] || return 1
  case "$sql" in
    *'WITH cart AS'*) printf '%s\n' "$TEST_QUERY_RESULT" ;;
    *'FROM transactions t WHERE t.checkout_token='*) printf '%s\n' "$TEST_VERIFIED_RESULT" ;;
    *'FROM transactions t WHERE t.invoice_number='*) printf '%s\n' "$TEST_VERIFIED_RESULT" ;;
    *'FROM transactions t WHERE t.id='*) printf '%s\n' "$TEST_DETAIL_RESULT" ;;
    *) printf 'Unexpected Transactions query: %s\n' "$sql" >&2; return 1 ;;
  esac
}
db_transaction(){
  printf '%s\n' "$1" >> "$TEST_SQL_LOG"
  [[ "$TEST_TX_FAIL" == 0 ]] || return 1
  printf '%s\n' "$TEST_TX_RESULT"
}
source "$ROOT/lib/modules/transactions.sh"

expect_rc 1 'Reject empty cart' transaction__normalize_cart
expect_rc 1 'Reject zero product ID' transaction__normalize_cart 0:1
expect_rc 1 'Reject zero quantity' transaction__normalize_cart 1:0
expect_rc 1 'Reject decimal quantity' transaction__normalize_cart 1:1.5
expect_rc 1 'Reject duplicate item IDs' transaction__normalize_cart 1:1 01:2
expect_rc 1 'Reject quantity overflow' transaction__normalize_cart 1:4294967296
pass 'Cart validation accepts only unique positive integer products and quantities'

expect_rc 1 'Reject PPN above 100 percent' transaction__percent 101
[[ "$(transaction__percent 11.5)" == 11.5 ]] || fail 'Accept decimal PPN rate'
expect_rc 1 'Reject zero promo duration' transaction__valid_days 0
pass 'Tax and promotion input validation'

: > "$TEST_SQL_LOG"
quote="$(transaction_calculate_total 7:2)" || fail 'Cart quote must use the server-side price calculation'
jq -e '.total == 10000 and .is_ready == true and .items_balance_ok == 1' >/dev/null <<< "$quote" || fail 'Quote JSON exposes price, readiness and batch balance checks'
grep -Fq 'product_promotions' "$TEST_SQL_LOG" || fail 'Quote reads effective promotion rows'
grep -Fq 'tax_settings' "$TEST_SQL_LOG" || fail 'Quote reads current tax setting'
grep -Fq 'inventory_batches' "$TEST_SQL_LOG" || fail 'Quote checks real batch availability and costing'
pass 'Quote applies PPN/promo and checks stock batch consistency'

: > "$TEST_SQL_LOG"
created="$(transaction_create 1 20000 7:2)" || fail 'Atomic transaction should return success from mock DB'
jq -e '.ok == true and .id == 42 and .total == 10000' >/dev/null <<< "$created" || fail 'Sale result JSON contract'
sql="$(cat "$TEST_SQL_LOG")"
grep -Fq 'INSERT INTO transactions(invoice_number,checkout_token,user_id,subtotal,discount_total,tax_setting_id,tax_percent_snapshot,tax_amount,total,paid,change_amount)' <<< "$sql" || fail 'Sale stores immutable financial and PPN snapshots'
grep -Fq 'INSERT INTO inventory_batches' <<< "$sql" && fail 'Sale must not create incoming inventory batches'
grep -Fq "ORDER BY (b.expires_on IS NULL),b.expires_on,b.received_at,b.id" <<< "$sql" || fail 'Sale must consume FEFO batches'
grep -Fq 'INSERT INTO stock_movement_batch_details' <<< "$sql" || fail 'Sale stores exact batch allocation history'
grep -Fq 'promo_percent_snapshot' <<< "$sql" || fail 'Sale snapshots promotion percentage per item'
grep -Fq 'COALESCE(costs.cost_total,0)' <<< "$sql" || fail 'Sale stores exact sum of allocated batch costs instead of rounded average multiplied by quantity'
pass 'Checkout persists tax, promo, cost and FEFO snapshots atomically'
TEST_TX_RESULT='{"ok":false}'
created_after_commit="$(transaction_create 1 20000 7:2)" || fail 'Committed invoice must be recognized even if mysql client result status is misleading'
jq -e '.ok == true and .invoice_number == "INV-TEST"' >/dev/null <<< "$created_after_commit" || fail 'Commit verification returns the persisted invoice snapshot'
TEST_TX_RESULT='{"ok":true,"id":42,"invoice_number":"INV-TEST","subtotal":10000,"discount_total":0,"tax_percent":0,"tax_amount":0,"total":10000,"paid":20000,"change_amount":10000,"cost_total":6000}'
pass 'Checkout confirms success by querying the committed invoice, preventing false failure and duplicate payment'

TEST_QUERY_RESULT='{"subtotal":10000,"discount_total":0,"tax_setting_id":null,"tax_percent":0,"tax_amount":0,"total":10000,"items_found":1,"items_requested":1,"items_priced":1,"items_in_stock":1,"items_costed":1,"items_balance_ok":1,"is_ready":true,"items":[]}'
expect_rc 5 'Return a distinct retryable status for payment below the final server-calculated total' transaction_create 1 9999 7:2
TEST_QUERY_FAIL=1
expect_rc 2 'Propagate quote database failure' transaction_calculate_total 7:2
TEST_QUERY_FAIL=0
TEST_TX_FAIL=1; TEST_VERIFIED_RESULT=''
expect_rc 2 'Propagate atomic checkout database failure' transaction_create 1 20000 7:2
TEST_TX_FAIL=0; TEST_VERIFIED_RESULT='{"ok":true,"id":42,"invoice_number":"INV-TEST","subtotal":10000,"discount_total":0,"tax_percent":"0.00","tax_amount":0,"total":10000,"paid":20000,"change_amount":10000,"cost_total":6000,"created_at":"2026-12-17 12:00:00"}'
pass 'Checkout fails closed on low payment or database error'

detail="$(transaction_get_detail 42)" || fail 'Transaction history detail query'
jq -e '.id == 42 and .tax_amount == 0' >/dev/null <<< "$detail" || fail 'Detail returns saved financial snapshot'
grep -Fq 'original_unit_price' "$TEST_SQL_LOG" || fail 'History detail includes original promotional price'
grep -Fq 'tax_percent_snapshot' "$TEST_SQL_LOG" || fail 'History detail includes saved tax rate'
expect_rc 1 'Reject zero transaction detail ID' transaction_get_detail 0
pass 'History details remain tied to the original sale snapshot'
printf 'PASS: seluruh pengujian Transactions v2 selesai.\n'
