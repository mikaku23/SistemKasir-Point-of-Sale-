#!/bin/bash
# MINI POS v2 Inventory contract tests. Database work is mocked; no live data is changed.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
fail(){ printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass(){ printf 'PASS: %s\n' "$1"; }
expect_rc(){ local expected="$1" label="$2" actual; shift 2; if "$@" >/dev/null 2>&1; then fail "$label (expected rc $expected, got 0)"; else actual=$?; fi; [[ "$actual" == "$expected" ]] || fail "$label (expected rc $expected, got $actual)"; pass "$label"; }

TEST_STOCK=0 TEST_ACTIVE=1 TEST_AVG=NULL TEST_TX_SQL=''
TEST_QUERY_LOG="$(mktemp)"; TEST_TX_LOG="$(mktemp)"; trap 'rm -f "$TEST_QUERY_LOG" "$TEST_TX_LOG"' EXIT

db_escape(){ local v="${1-}"; v="${v//\\/\\\\}"; v="${v//\'/\\\'}"; printf '%s' "$v"; }
db_query(){
  local sql="$1"; printf '%s\n' "$sql" >> "$TEST_QUERY_LOG"
  case "$sql" in
    *'SELECT DISTINCT product_id FROM inventory_batches'*) return 0 ;;
    *'SELECT COUNT(*) FROM suppliers WHERE id='*) printf '1' ;;
    *'SELECT CONCAT(is_active,'*) printf '%s|%s|%s' "$TEST_ACTIVE" "$TEST_STOCK" "$TEST_AVG" ;;
    *'SELECT COALESCE(SUM(quantity_remaining),0) FROM inventory_batches'*) printf '%s' "$TEST_STOCK" ;;
    *'FROM products p WHERE p.is_active=1'*) printf '%s' '[]' ;;
    *'FROM stock_movements sm'*) printf '%s' '[]' ;;
    *) printf 'Unexpected mock SQL: %s\n' "$sql" >&2; return 1 ;;
  esac
}
db_transaction(){
  TEST_TX_SQL="$1"
  printf '%s\n' "$1" >> "$TEST_TX_LOG"
  case "$1" in
    *'/* inventory_add_batch */'*)
      TEST_STOCK=25; TEST_AVG='60000.000000'
      printf '%s\n' '{"ok":true,"batch_id":11,"expires_on":"2027-12-17","product":{"id":7,"product_code":"SKU-7","name":"Soda","stock":25,"average_cost":"60000.000000","stock_value":"1500000"},"movement":{"id":12,"movement_type":"IN","quantity":25,"stock_before":0,"stock_after":25,"unit_cost_snapshot":"60000","cost_total":1500000,"notes":"test"}}'
      ;;
    *'/* inventory_fefo_take */'*)
      TEST_STOCK=20
      printf '%s\n' '{"ok":true,"product":{"id":7,"product_code":"SKU-7","name":"Soda","stock":20,"average_cost":"60000.000000"},"movement":{"id":13,"movement_type":"OUT","quantity":5,"unit_cost_snapshot":"60000","cost_total":300000,"stock_before":25,"stock_after":20,"notes":"damaged"}}'
      ;;
    *'/* inventory_expire_due */'*)
      printf '%s\n' '{"ok":true,"expired_quantity":3,"movement_id":14}'
      ;;
    *) printf 'Unexpected mocked transaction SQL.\n' >&2; return 1 ;;
  esac
}

source "$ROOT/lib/core/validation.sh"
source "$ROOT/lib/modules/inventory.sh"
source "$ROOT/lib/modules/inventory.sh"
source "$ROOT/cli/modules/inventory.sh"
source "$ROOT/cli/modules/inventory.sh"
declare -F cli_inventory__opening_valuation >/dev/null || fail 'CLI exposes opening stock valuation'
grep -Fq '[8] Valuasi saldo stok lama' "$ROOT/cli/modules/inventory.sh" || fail 'CLI includes opening valuation option'
pass 'CLI inventory exposes FEFO, expired history, and legacy opening valuation'

expect_rc 1 'Reject zero actor ID' inventory_add 0 7 1 1000 365 test IN 9
expect_rc 1 'Reject stock IN without a supplier' inventory_add 77 7 1 1000 365 test IN 0
expect_rc 1 'Reject zero product ID' inventory_add 77 0 1 1000 365 test IN 9
expect_rc 1 'Reject zero quantity before touching database' inventory_add 77 7 0 1000 365 test IN 9
expect_rc 1 'Reject zero unit cost' inventory_add 77 7 1 0 365 test IN 9
expect_rc 1 'Reject decimal quantity' inventory_add 77 7 1.5 1000 365 test IN 9
expect_rc 1 'Reject invalid expiry duration' inventory_add 77 7 1 1000 36501 test IN 9
expect_rc 1 'Reject adjustment without explanation' inventory_adjust 77 7 1 ''
expect_rc 1 'Reject invalid history movement' inventory_history '' DELETE 20
pass 'Inventory input and monetary validation'

# Every stock-in event must create a distinct batch; value = quantity * unit cost.
TEST_STOCK=0 TEST_ACTIVE=1 TEST_AVG=NULL
added="$(inventory_add 77 7 25 60000 365 'supplier receipt' IN 9)" || fail 'Stock IN should succeed in mock transaction'
jq -e '.ok == true and .batch_id == 11 and .movement.cost_total == 1500000' >/dev/null <<< "$added" || fail 'Stock IN returns batch and total acquisition cost'
grep -Fq 'INSERT INTO inventory_batches' "$TEST_TX_LOG" || fail 'IN inserts a new receipt batch'
grep -Fq 'supplier_id,quantity_received' "$TEST_TX_LOG" || fail 'IN links received batch to supplier'
grep -Fq 'DATE_ADD(CURDATE(), INTERVAL 365 DAY)' "$TEST_TX_LOG" || fail 'IN persists the expiry date'
grep -Fq 'average_cost=ROUND' "$TEST_TX_LOG" || fail 'IN recalculates weighted average HPP'
pass 'IN creates batch, expiry date, batch cost, and weighted-average HPP'

# inventory_add is captured with command substitution, so mock DB state must be
# mirrored explicitly in the parent shell before the following OUT test.
TEST_STOCK=25 TEST_ACTIVE=1 TEST_AVG='60000.000000'

# OUT consumes nearest expiry first and records allocation detail per batch.
issued="$(inventory_issue 77 7 5 'damaged')" || fail 'Stock OUT should succeed in mock transaction'
jq -e '.movement.movement_type == "OUT" and .movement.stock_after == 20' >/dev/null <<< "$issued" || fail 'OUT movement snapshot'
grep -Fq 'ORDER BY (b.expires_on IS NULL),b.expires_on,b.received_at,b.id' "$TEST_TX_LOG" || fail 'OUT must allocate FEFO order'
grep -Fq 'INSERT INTO stock_movement_batch_details' "$TEST_TX_LOG" || fail 'OUT records exact batch allocation'
pass 'OUT allocates FEFO and stores audit-level batch-cost details'

# A stock adjustment increase must ask for a cost basis; legacy positive stock can be valued once.
expect_rc 1 'Reject upward adjustment without a cost basis' inventory_adjust 77 7 30 'stock opname'
grep -Fq '0 = tanpa expired' "$ROOT/cli/modules/inventory.sh" || fail 'CLI explains zero as no expiry'

# API route definitions and CLI labels remain in sync with backend contracts.
grep -Fq "inventory.opening_valuation" "$ROOT/lib/api/router.sh" || fail 'Router exposes opening stock valuation'
grep -Fq "'EXPIRED'" "$ROOT/lib/modules/inventory.sh" || fail 'Inventory history permits EXPIRED movements'
grep -Fq 'expires_on<CURDATE()' "$ROOT/lib/modules/inventory.sh" || fail 'Expired stock is processed after expiry date passes'
pass 'Inventory API/router exposes opening valuation and expiry audit'
printf 'PASS: seluruh pengujian modul Inventory v2 selesai.\n'
