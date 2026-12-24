#!/bin/bash
# GUI-only read endpoints for batch directory/detail, mocked without MariaDB.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail(){ printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass(){ printf 'PASS: %s\n' "$1"; }
source "$ROOT/lib/api/router.sh"
source "$ROOT/lib/api/routes/inventory.sh"
SQL_LOG="$(mktemp)"
trap 'rm -f "$SQL_LOG"' EXIT
API_METHOD=GET API_STATUS=200 API_MESSAGE='' API_DATA='null'
api_set_success(){ API_STATUS=200; API_MESSAGE="$1"; API_DATA="$2"; }
api_set_error(){ API_STATUS="$1"; API_MESSAGE="$2"; API_DATA='null'; }
db_escape(){ local v="$1"; v="${v//\\/\\\\}"; v="${v//\'/\\\'}"; printf '%s' "$v"; }
db_query(){ printf '%s\n' "$1" > "$SQL_LOG"; printf '[]'; }

QUERY_STRING='supplier_id=3&date_from=2026-12-01&date_to=2026-12-21&status=available&search=Roti+Manis&limit=5000'
api_route_inventory_batches_list
[[ "$API_STATUS" == 200 ]] || fail 'Batch list route should return success for valid filters'
[[ "$API_MESSAGE" == 'Direktori batch berhasil dimuat.' ]] || fail 'Batch list success message is stable'
grep -q "b.supplier_id=3" "$SQL_LOG" || fail 'Supplier filter must be applied to SQL'
grep -q "b.received_at >= '2026-12-01 00:00:00'" "$SQL_LOG" || fail 'Start date filter must be inclusive'
grep -q "DATE_ADD('2026-12-21', INTERVAL 1 DAY)" "$SQL_LOG" || fail 'End date filter must be inclusive'
grep -q "Roti Manis" "$SQL_LOG" || fail 'Search filter must be applied'
grep -q "ORDER BY b.id DESC" "$SQL_LOG" || fail 'Batch directory must order newest ID first'
grep -q "'purchase_value'" "$SQL_LOG" || fail 'Batch directory must return purchase value'
pass 'Batch directory validates filters and queries purchase value in newest-first order'

: > "$SQL_LOG"
QUERY_STRING='supplier_id=all&date_from=2026-02-31'
api_route_inventory_batches_list
[[ "$API_STATUS" == 422 && ! -s "$SQL_LOG" ]] || fail 'Invalid dates must be rejected before SQL execution'
pass 'Batch directory rejects invalid dates before database access'

: > "$SQL_LOG"
QUERY_STRING='date_from=2026-12-20&date_to=2026-12-01'
api_route_inventory_batches_list
[[ "$API_STATUS" == 422 && ! -s "$SQL_LOG" ]] || fail 'Reversed date ranges must be rejected'
pass 'Batch directory rejects reversed date ranges'

QUERY_STRING='id=12'
api_route_inventory_batch_detail
[[ "$API_STATUS" == 200 ]] || fail 'Batch detail route should return success for a valid ID'
grep -q "WHERE b.id=12" "$SQL_LOG" || fail 'Batch detail must be scoped to requested batch ID'
grep -q 'stock_movement_batch_details' "$SQL_LOG" || fail 'Batch detail must include traced batch movement allocations'
grep -q "'remaining_value'" "$SQL_LOG" || fail 'Batch detail must return remaining inventory value'
pass 'Batch detail exposes purchase/remaining value and batch-linked movement trace'

QUERY_STRING='id=0'
api_route_inventory_batch_detail
[[ "$API_STATUS" == 422 ]] || fail 'Invalid batch ID must be rejected'
pass 'Batch detail rejects invalid IDs'

printf 'PASS: seluruh pengujian direktori dan detail batch GUI selesai.\n'
