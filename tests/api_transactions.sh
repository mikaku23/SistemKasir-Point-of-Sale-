#!/bin/bash
# Transactions route payload validation and status mapping tests.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$1"; }

TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT
TEST_CALC_RC=0
TEST_CREATE_RC=0
TEST_CREATE_LOG="$TEST_ROOT/create.args"
TEST_CALC_LOG="$TEST_ROOT/calculate.args"
TEST_CALC_JSON='{"total":20000,"items_requested":1,"items_found":1,"items_priced":1,"items_in_stock":1,"items_costed":1,"is_ready":1}'

api_set_success() { API_STATUS=200; API_MESSAGE="$1"; API_DATA="${2:-null}"; }
api_set_error() { API_STATUS="$1"; API_MESSAGE="$2"; API_DATA="${3:-null}"; }
transaction_calculate_total() {
    printf '%s\n' "$*" > "$TEST_CALC_LOG"
    (( TEST_CALC_RC == 0 )) || return "$TEST_CALC_RC"
    printf '%s\n' "$TEST_CALC_JSON"
}
transaction_create() {
    printf '%s\n' "$*" > "$TEST_CREATE_LOG"
    (( TEST_CREATE_RC == 0 )) || return "$TEST_CREATE_RC"
    printf '%s\n' '{"id":44,"invoice_number":"INV-44","total":20000,"paid":25000,"change_amount":5000}'
}
source "$ROOT/lib/api/routes/transactions.sh"

API_JSON='{"items":[{"product_id":7,"quantity":2}]}'
api_route_transactions_calculate
[[ "$API_STATUS" == 200 ]] || fail "Valid transactions.calculate should return 200 (got ${API_STATUS:-unset}; message=${API_MESSAGE:-unset}; jq=$(jq --version 2>/dev/null || printf unavailable))"
jq -e '.is_ready == 1 and .total == 20000' >/dev/null <<< "$API_DATA" || fail 'Calculate route data shape'
pass 'Cart calculation route validates and returns server-calculated readiness/total'

API_JSON='{"items":[{"product_id":7,"quantity":2},{"product_id":8,"quantity":1}]}'
api_route_transactions_calculate
[[ "$API_STATUS" == 200 && "$(cat "$TEST_CALC_LOG")" == '7:2 8:1' ]] || fail 'Calculate route must collect multiple valid cart lines in order'
pass 'Cart calculation supports multiple product lines without changing their order'

for invalid in \
    '{"items":[]}' \
    '{"items":[{"product_id":"7","quantity":2}]}' \
    '{"items":[{"product_id":7.5,"quantity":2}]}' \
    '{"items":[{"product_id":7,"quantity":0}]}' \
    '{"items":[{"product_id":7,"quantity":4294967296}]}' \
    '{"items":[{"product_id":9007199254740992,"quantity":1}]}' ; do
    API_JSON="$invalid"
    api_route_transactions_calculate
    [[ "$API_STATUS" == 422 ]] || fail "Invalid calculate payload should return 422: $invalid"
done
pass 'Cart calculation rejects empty, string, fractional, zero and out-of-range inputs'
TEST_CALC_RC=2
API_JSON='{"items":[{"product_id":7,"quantity":2}]}'
api_route_transactions_calculate
[[ "$API_STATUS" == 500 ]] || fail 'Calculate DB failure should return 500'
TEST_CALC_RC=0

API_JSON='{"paid":25000,"items":[{"product_id":7,"quantity":2}],"total":1,"price":1}'
SESSION_USER_ID=1
api_route_transactions_create
[[ "$API_STATUS" == 200 ]] || fail 'Valid sale request should return 200'
[[ "$(cat "$TEST_CREATE_LOG")" == '1 25000 7:2' ]] || fail 'Route must pass only authenticated user, paid and product/quantity; ignore client price/total'
jq -e '.id == 44 and .change_amount == 5000' >/dev/null <<< "$API_DATA" || fail 'Create route result JSON'
pass 'Sale route delegates only trusted identity and cart data; client price/total are ignored'

for invalid in \
    '{"paid":"25000","items":[{"product_id":7,"quantity":2}]}' \
    '{"paid":25000.5,"items":[{"product_id":7,"quantity":2}]}' \
    '{"paid":25000,"items":[]}' \
    '{"paid":25000,"items":[{"product_id":7,"quantity":0}]}' ; do
    API_JSON="$invalid"
    api_route_transactions_create
    [[ "$API_STATUS" == 422 ]] || fail "Invalid transaction payload should return 422: $invalid"
done
pass 'Sale route rejects malformed payment and item data'
TEST_CREATE_RC=3
API_JSON='{"paid":25000,"items":[{"product_id":7,"quantity":2}]}'
api_route_transactions_create
[[ "$API_STATUS" == 422 ]] || fail 'Stock/HPP business rule rejection should return 422'
TEST_CREATE_RC=5
api_route_transactions_create
[[ "$API_STATUS" == 422 && "$API_MESSAGE" == *'Pembayaran kurang'* ]] || fail 'Retryable insufficient payment should return a clear 422 message'
TEST_CREATE_RC=2
api_route_transactions_create
[[ "$API_STATUS" == 500 ]] || fail 'Database failure should return 500'

printf 'PASS: seluruh pengujian Transactions API selesai.\n'
