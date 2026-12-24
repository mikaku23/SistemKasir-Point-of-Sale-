#!/bin/bash
# Validate stock while entering quantity, without touching a real database.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$1"; }

source lib/core/validation.sh
source lib/core/format.sh
source lib/modules/transactions.sh
source cli/modules/transactions.sh

CLI_USER_ID=1
TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TEST_DIR"' EXIT
CREATE_LOG="$TEST_DIR/create.log"
QUOTE_LOG="$TEST_DIR/quote.log"
PRODUCT_CALLS=0
CALL_COUNT_FILE="$TEST_DIR/product-calls"
STOCK_REFRESH_MODE=0

product_list() {
    [[ "${1:-active}" == active ]] || return 1
    local call_count stock=20
    call_count="$(cat "$CALL_COUNT_FILE" 2>/dev/null || printf '0')"
    call_count=$((call_count + 1))
    printf '%s\n' "$call_count" > "$CALL_COUNT_FILE"
    if [[ "$STOCK_REFRESH_MODE" == 1 && "$call_count" == 2 ]]; then stock=0; fi
    cat <<JSON
[
  {"id":7,"product_code":"BRG-26-007","name":"Celana","price":1000,"final_price":1000,"promo_percent":0,"stock":$stock},
  {"id":1,"product_code":"BRG-26-001","name":"Indomie Goreng","price":3500,"final_price":3500,"promo_percent":0,"stock":0}
]
JSON
}

transaction_calculate_total() {
    local cart_item="${1:-}" qty total
    printf '%s\n' "$*" >> "$QUOTE_LOG"
    qty="${cart_item#*:}"
    [[ "$qty" =~ ^[0-9]+$ ]] || qty=1
    total=$((qty * 1000))
    jq -cn --argjson qty "$qty" --argjson total "$total" '{
      "subtotal":$total,"discount_total":0,"tax_percent":"0.00","tax_amount":0,
      "total":$total,"is_ready":true,"items_found":1,"items_requested":1,
      "items_in_stock":1,"items_costed":1,
      "items":[{"name":"Celana","quantity":$qty,"original_price":1000,
                "promo_percent":0,"final_price":1000,"subtotal":$total}]
    }'
}

transaction_create() {
    printf '%s %s %s\n' "$1" "$2" "${3:-}" >> "$CREATE_LOG"
    jq -cn --argjson paid "$2" '{"ok":true,"id":91,"invoice_number":"INV-TEST-0091-001","total":$paid,"paid":$paid,"change_amount":0}'
}

transaction_get_detail() {
    jq -cn '{"id":91,"invoice_number":"INV-TEST-0091-001","created_at":"2026-12-19 10:00:00","cashier":"Admin","subtotal":1000,"discount_total":0,"tax_percent":"0.00","tax_amount":0,"total":1000,"paid":1000,"change_amount":0,"items":[]}'
}

cli_transactions__print_receipt() {
    jq -e '.invoice_number == "INV-TEST-0091-001"' >/dev/null <<< "$1"
    printf 'TEST_RECEIPT_OK\n'
}

# 1) One overstock attempt is rejected, then a valid amount is accepted.
: > "$CREATE_LOG"
: > "$QUOTE_LOG"
PRODUCT_CALLS=0
printf '0\n' > "$CALL_COUNT_FILE"
STOCK_REFRESH_MODE=0
output="$(printf '7\n23\n20\n\n20000\n' | cli_transactions__sale 2>&1)" || fail 'A valid quantity after an overstock warning should complete checkout'
grep -q 'Stok tidak cukup. Tersedia 20 unit. Percobaan gagal 1/3.' <<< "$output" || fail 'Overstock warning and first retry counter are visible'
grep -q 'Masukkan jumlah maksimal 20 unit.' <<< "$output" || fail 'Cashier is told the valid maximum quantity'
[[ "$(wc -l < "$QUOTE_LOG")" -eq 1 ]] || fail 'Quote must be calculated only after a valid quantity is accepted'
[[ "$(wc -l < "$CREATE_LOG")" -eq 1 ]] || fail 'Checkout must be called once after valid quantity'
grep -q '^1 20000 7:20$' "$CREATE_LOG" || fail 'Only the accepted quantity is sent to checkout'
grep -q 'TEST_RECEIPT_OK' <<< "$output" || fail 'Successful quantity retry prints receipt'
pass 'Quantity above stock is rejected, then a valid quantity is accepted'

# 2) Three overstock quantities cancel the whole checkout before quote/payment.
: > "$CREATE_LOG"
: > "$QUOTE_LOG"
PRODUCT_CALLS=0
printf '0\n' > "$CALL_COUNT_FILE"
STOCK_REFRESH_MODE=0
output="$(printf '7\n21\n22\n23\n' | cli_transactions__sale 2>&1)" || fail 'Three invalid quantities should cancel cleanly'
grep -q 'Percobaan gagal 1/3' <<< "$output" || fail 'First quantity attempt is counted'
grep -q 'Percobaan gagal 2/3' <<< "$output" || fail 'Second quantity attempt is counted'
grep -q 'Percobaan gagal 3/3' <<< "$output" || fail 'Third quantity attempt is counted'
grep -q 'Transaksi dibatalkan' <<< "$output" || fail 'Third failed attempt cancels the transaction'
[[ ! -s "$QUOTE_LOG" ]] || fail 'No cart quote should be calculated after all quantity attempts fail'
[[ ! -s "$CREATE_LOG" ]] || fail 'No transaction should be committed after all quantity attempts fail'
pass 'Three overstock attempts cancel before quote, payment, or stock deduction'

# 3) Stock is re-read after product ID selection; a now-empty product is rejected.
: > "$CREATE_LOG"
: > "$QUOTE_LOG"
PRODUCT_CALLS=0
printf '0\n' > "$CALL_COUNT_FILE"
STOCK_REFRESH_MODE=1
output="$(printf '7\n7\n3\n\n3000\n' | cli_transactions__sale 2>&1)" || fail 'Re-selecting after stock refresh should work'
grep -q 'Stok barang ID 7 sudah habis' <<< "$output" || fail 'The latest zero stock is detected before quantity input'
[[ "$(wc -l < "$CREATE_LOG")" -eq 1 ]] || fail 'Only the reselected in-stock item should be committed'
grep -q '^1 3000 7:3$' "$CREATE_LOG" || fail 'The accepted quantity after stock refresh is committed'
pass 'Stock is refreshed at product selection and stale stock is rejected'

# 4) Pressing Enter at quantity prompt cancels safely.
: > "$CREATE_LOG"
: > "$QUOTE_LOG"
PRODUCT_CALLS=0
printf '0\n' > "$CALL_COUNT_FILE"
STOCK_REFRESH_MODE=0
output="$(printf '7\n\n' | cli_transactions__sale 2>&1)" || fail 'Blank quantity should cancel cleanly'
grep -q 'Input jumlah dibatalkan' <<< "$output" || fail 'Blank quantity cancellation is visible'
[[ ! -s "$CREATE_LOG" ]] || fail 'Blank quantity must not call checkout'
pass 'Cashier can cancel safely at the quantity prompt'

printf 'PASS: seluruh pengujian validasi jumlah dan stok CLI v6.4 selesai.\n'
