#!/bin/bash
# Exercise the CLI cashier payment-retry flow without touching a real database.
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
REPRICE_MODE=0

product_list() {
    [[ "${1:-active}" == active ]] || return 1
    cat <<'JSON'
[
  {"id":7,"product_code":"BRG-26-007","name":"Celana","price":10000,"final_price":10000,"promo_percent":0,"stock":10},
  {"id":1,"product_code":"BRG-26-001","name":"Indomie Goreng","price":3500,"final_price":3500,"promo_percent":0,"stock":0}
]
JSON
}

transaction_calculate_total() {
    local call_no total
    printf 'quote\n' >> "$QUOTE_LOG"
    call_no="$(wc -l < "$QUOTE_LOG")"
    total=10000
    if [[ "$REPRICE_MODE" == 1 && "$call_no" -ge 2 ]]; then total=12000; fi
    jq -cn --argjson total "$total" '{
      "subtotal":$total,"discount_total":0,"tax_percent":"0.00","tax_amount":0,
      "total":$total,"is_ready":true,"items_found":1,"items_requested":1,
      "items_in_stock":1,"items_costed":1,
      "items":[{"name":"Celana","quantity":2,"original_price":5000,
                "promo_percent":0,"final_price":5000,"subtotal":$total}]
    }'
}

transaction_create() {
    local actor="$1" paid="$2" call_no
    shift 2
    printf '%s %s\n' "$actor $paid" "$*" >> "$CREATE_LOG"
    call_no="$(wc -l < "$CREATE_LOG")"
    if [[ "$REPRICE_MODE" == 1 && "$call_no" == 1 ]]; then
        return 5
    fi
    jq -cn --argjson paid "$paid" '{"ok":true,"id":91,"invoice_number":"INV-TEST-0091-001","total":10000,"paid":$paid,"change_amount":($paid-10000)}'
}

transaction_get_detail() {
    jq -cn '{"id":91,"invoice_number":"INV-TEST-0091-001","created_at":"2026-12-19 10:00:00","cashier":"Admin","subtotal":10000,"discount_total":0,"tax_percent":"0.00","tax_amount":0,"total":10000,"paid":10000,"change_amount":0,"items":[]}'
}

cli_transactions__print_receipt() {
    jq -e '.invoice_number == "INV-TEST-0091-001"' >/dev/null <<< "$1"
    printf 'TEST_RECEIPT_OK\n'
}

# 1) Three insufficient attempts cancel safely, without calling checkout.
: > "$CREATE_LOG"
: > "$QUOTE_LOG"
REPRICE_MODE=0
output="$(printf '7\n2\n\n5000\n7000\n9999\n' | cli_transactions__sale 2>&1)" || fail 'Three insufficient attempts should be handled as a normal cancellation'
[[ ! -s "$CREATE_LOG" ]] || fail 'Checkout must not be called when all three payments are insufficient'
grep -q 'Pembayaran kurang Rp5.000. Percobaan gagal 1/3.' <<< "$output" || fail 'First insufficient-payment warning is visible'
grep -q 'Pembayaran kurang Rp3.000. Percobaan gagal 2/3.' <<< "$output" || fail 'Second insufficient-payment warning is visible'
grep -q 'Pembayaran kurang Rp1. Percobaan gagal 3/3.' <<< "$output" || fail 'Third insufficient-payment warning is visible'
grep -q 'Transaksi dibatalkan' <<< "$output" || fail 'Cancellation message is visible'
grep -q 'stok tidak berubah' <<< "$output" || fail 'Cancellation guarantees stock was not reduced'
! grep -q 'BRG-26-001' <<< "$output" || fail 'Zero-stock products are hidden from the cashier item list'
pass 'Three insufficient payment attempts cancel without creating a transaction or reducing stock'

# 2) Insufficient first entry is retried; the sufficient second entry commits once.
: > "$CREATE_LOG"
: > "$QUOTE_LOG"
output="$(printf '7\n2\n\n5000\n10000\n' | cli_transactions__sale 2>&1)" || fail 'Retry then successful payment should complete'
[[ "$(wc -l < "$CREATE_LOG")" -eq 1 ]] || fail 'Checkout must be called exactly once after a sufficient amount'
grep -q '^1 10000 7:2$' "$CREATE_LOG" || fail 'Only the accepted payment amount is sent to checkout'
grep -q 'Pembayaran kurang Rp5.000. Percobaan gagal 1/3.' <<< "$output" || fail 'Shortfall and retry count are displayed in Rupiah'
! grep -q 'PEMBAYARAN$' <<< "$output" || fail 'Payment section heading should not clutter the CLI'
grep -q 'Uang diterima (Rupiah):' <<< "$output" || fail 'Cashier is prompted immediately after the total'
grep -q 'TEST_RECEIPT_OK' <<< "$output" || fail 'Successful retry prints the committed receipt'
pass 'A sufficient second payment attempt completes checkout exactly once'

# 3) Overpayment remains valid and is sent to checkout so change can be returned.
: > "$CREATE_LOG"
: > "$QUOTE_LOG"
REPRICE_MODE=0
output="$(printf '7\n2\n\n12000\n' | cli_transactions__sale 2>&1)" || fail 'Overpayment should be accepted'
[[ "$(wc -l < "$CREATE_LOG")" -eq 1 ]] || fail 'Overpayment should create exactly one transaction'
grep -q '^1 12000 7:2$' "$CREATE_LOG" || fail 'The overpaid amount must be preserved for change calculation'
grep -q 'TEST_RECEIPT_OK' <<< "$output" || fail 'Overpayment should still produce receipt'
pass 'Overpayment is accepted and remains eligible for normal change calculation'

# 4) An amount may become insufficient if the authoritative server quote changes.
# The CLI refreshes the quote, consumes the current attempt, and asks again.
: > "$CREATE_LOG"
: > "$QUOTE_LOG"
REPRICE_MODE=1
output="$(printf '7\n2\n\n10000\n12000\n' | cli_transactions__sale 2>&1)" || fail 'Server repricing should allow a new payment attempt'
[[ "$(wc -l < "$CREATE_LOG")" -eq 2 ]] || fail 'Expected one declined stale amount and one accepted retry'
grep -q 'Total diperbarui. Pembayaran kurang Rp2.000. Percobaan gagal 1/3.' <<< "$output" || fail 'A repriced total produces a compact insufficient-payment warning'
grep -q 'TEST_RECEIPT_OK' <<< "$output" || fail 'Receipt prints after server-repriced amount is accepted'
pass 'CLI refreshes authoritative total and retries when tax/promo/price changes during checkout'

# 5) Blank payment input explicitly cancels without a DB checkout call.
: > "$CREATE_LOG"
: > "$QUOTE_LOG"
REPRICE_MODE=0
output="$(printf '7\n2\n\n\n' | cli_transactions__sale 2>&1)" || fail 'Blank payment should cancel cleanly'
[[ ! -s "$CREATE_LOG" ]] || fail 'Blank payment must not call checkout'
grep -q 'Pembayaran dibatalkan oleh pengguna' <<< "$output" || fail 'Blank-input cancellation message is visible'
pass 'Cashier can cancel payment cleanly by pressing Enter'

printf 'PASS: seluruh pengujian retry pembayaran CLI v6.3 selesai.\n'
