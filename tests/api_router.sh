#!/bin/bash
# Router guard/dispatch tests without Apache or a live database.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$1"; }

source "$ROOT/lib/core/response.sh"
source "$ROOT/lib/api/router.sh"
MINI_POS_MAX_REQUEST_BYTES=65536
SESSION_REQUIRED_RC=0
CSRF_REQUIRED_RC=0
SESSION_CALLS=0
CSRF_CALLS=0
ROUTE_CALLS=0
HEALTH_CALLS=0
db_ping() { HEALTH_CALLS=$((HEALTH_CALLS+1)); return 0; }
# Override boundary functions after sourcing the real router.
api_require_session() { SESSION_CALLS=$((SESSION_CALLS+1)); (( SESSION_REQUIRED_RC == 0 )) || { api_set_error 401 'No session'; return 1; }; }
api_require_csrf() { CSRF_CALLS=$((CSRF_CALLS+1)); (( CSRF_REQUIRED_RC == 0 )) || { api_set_error 403 'No CSRF'; return 1; }; }
api_route_products_list() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'ok' 'null'; }
api_route_suppliers_list() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'ok' '[]'; }
api_route_suppliers_create() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'ok' 'null'; }
api_route_inventory_list() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'ok' 'null'; }
api_route_inventory_history() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'ok' 'null'; }
api_route_inventory_batches_list() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'batch-list' '[]'; }
api_route_inventory_batch_detail() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'batch-detail' '{}'; }
api_route_inventory_add() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'ok' 'null'; }
api_route_inventory_issue() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'ok' 'null'; }
api_route_inventory_adjust() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'ok' 'null'; }
api_route_products_create() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'ok' 'null'; }
api_route_transactions_create() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'ok' 'null'; }
api_route_transactions_calculate() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'ok' 'null'; }
api_emit() { EMITTED_STATUS="$API_STATUS"; }

REQUEST_METHOD=GET QUERY_STRING='action=system.health' CONTENT_LENGTH=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$HEALTH_CALLS" == 1 && "$SESSION_CALLS" == 0 ]] || fail 'Public system.health must verify DB without requiring a session'
pass 'Public system.health checks MariaDB without requiring login'

REQUEST_METHOD=GET QUERY_STRING='action=products.list' CONTENT_LENGTH=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == 1 && "$CSRF_CALLS" == 0 && "$ROUTE_CALLS" == 1 ]] || fail 'Products GET must require session but not CSRF'
pass 'Protected Products GET dispatches only after session validation'

REQUEST_METHOD=GET QUERY_STRING='action=inventory.list' CONTENT_LENGTH=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == 2 && "$CSRF_CALLS" == 0 && "$ROUTE_CALLS" == 2 ]] || fail 'Inventory GET must require session'
pass 'Inventory list GET is connected to the central router and protected by session'

REQUEST_METHOD=GET QUERY_STRING='action=inventory.history' CONTENT_LENGTH=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == 3 && "$CSRF_CALLS" == 0 && "$ROUTE_CALLS" == 3 ]] || fail 'Inventory history GET must require session'
pass 'Inventory movement history GET is connected and session-protected'

REQUEST_METHOD=POST QUERY_STRING='action=inventory.add' CONTENT_TYPE=application/json CONTENT_LENGTH=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == 4 && "$CSRF_CALLS" == 1 && "$ROUTE_CALLS" == 4 ]] || fail 'Inventory add must require session and CSRF'
pass 'Inventory stock-in POST requires both session and CSRF'

REQUEST_METHOD=POST QUERY_STRING='action=inventory.issue' CONTENT_TYPE=application/json CONTENT_LENGTH=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$CSRF_CALLS" == 2 && "$ROUTE_CALLS" == 5 ]] || fail 'Inventory issue must require CSRF'
pass 'Inventory stock-out POST is dispatched securely'

REQUEST_METHOD=POST QUERY_STRING='action=inventory.adjust' CONTENT_TYPE=application/json CONTENT_LENGTH=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$CSRF_CALLS" == 3 && "$ROUTE_CALLS" == 6 ]] || fail 'Inventory adjustment must require CSRF'
pass 'Inventory adjustment POST is dispatched securely'

REQUEST_METHOD=POST QUERY_STRING='action=products.create' CONTENT_TYPE=application/json CONTENT_LENGTH=0
SESSION_REQUIRED_RC=0 CSRF_REQUIRED_RC=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == 7 && "$CSRF_CALLS" == 4 && "$ROUTE_CALLS" == 7 ]] || fail 'Products POST must require session + CSRF'
pass 'Products POST requires both session and CSRF before dispatch'

REQUEST_METHOD=POST QUERY_STRING='action=products.create' CONTENT_TYPE=application/json CONTENT_LENGTH=0
SESSION_REQUIRED_RC=0 CSRF_REQUIRED_RC=1
api_main
[[ "$EMITTED_STATUS" == 403 && "$ROUTE_CALLS" == 7 ]] || fail 'Rejected CSRF request must not reach mutation route'
pass 'Invalid CSRF blocks mutation before route execution'

REQUEST_METHOD=POST QUERY_STRING='action=transactions.create' CONTENT_TYPE=application/json CONTENT_LENGTH=0
SESSION_REQUIRED_RC=1 CSRF_REQUIRED_RC=0
api_main
[[ "$EMITTED_STATUS" == 401 && "$ROUTE_CALLS" == 7 ]] || fail 'Missing session must block transaction'
pass 'Missing session blocks protected transaction mutation'


REQUEST_METHOD=POST QUERY_STRING='action=transactions.calculate' CONTENT_TYPE=application/json CONTENT_LENGTH=0
SESSION_REQUIRED_RC=0 CSRF_REQUIRED_RC=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$CSRF_CALLS" == 6 && "$ROUTE_CALLS" == 8 ]] || fail 'Transaction calculation must require session + CSRF'
pass 'Non-mutating cart calculation is still protected with session + CSRF'

REQUEST_METHOD=DELETE QUERY_STRING='action=products.list'
api_main
[[ "$EMITTED_STATUS" == 405 ]] || fail 'Unsupported HTTP method must return 405'
pass 'Unsupported methods are rejected'

REQUEST_METHOD=POST QUERY_STRING='action=products.create' CONTENT_TYPE=application/json CONTENT_LENGTH=1048577
api_main
[[ "$EMITTED_STATUS" == 413 ]] || fail 'Request larger than configured max must return 413'
pass 'Oversized body is rejected before reading/parsing it'

REQUEST_METHOD=GET QUERY_STRING='action=no%2eroute'
api_main
[[ "$EMITTED_STATUS" == 404 ]] || fail 'Unknown route after one-time URL decoding must return 404'
pass 'Router URL-decodes action once and rejects unknown actions'

before_session="$SESSION_CALLS"; before_routes="$ROUTE_CALLS"
REQUEST_METHOD=GET QUERY_STRING='action=suppliers.list&status=active' CONTENT_LENGTH=0
SESSION_REQUIRED_RC=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == $((before_session+1)) && "$ROUTE_CALLS" == $((before_routes+1)) ]] || fail 'Supplier list must require a session before dispatch'
pass 'Supplier list is session-protected'

before_session="$SESSION_CALLS"; before_csrf="$CSRF_CALLS"; before_routes="$ROUTE_CALLS"
REQUEST_METHOD=POST QUERY_STRING='action=suppliers.create' CONTENT_TYPE=application/json CONTENT_LENGTH=0
SESSION_REQUIRED_RC=0; CSRF_REQUIRED_RC=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == $((before_session+1)) && "$CSRF_CALLS" == $((before_csrf+1)) && "$ROUTE_CALLS" == $((before_routes+1)) ]] || fail 'Supplier create must require session and CSRF before dispatch'
pass 'Supplier create requires session and CSRF'

before_routes="$ROUTE_CALLS"
REQUEST_METHOD=POST QUERY_STRING='action=suppliers.create' CONTENT_TYPE=application/json CONTENT_LENGTH=0
SESSION_REQUIRED_RC=0; CSRF_REQUIRED_RC=1
api_main
[[ "$EMITTED_STATUS" == 403 && "$ROUTE_CALLS" == "$before_routes" ]] || fail 'Invalid CSRF must block supplier mutations'
pass 'Invalid CSRF blocks supplier mutation'

before_session="$SESSION_CALLS"; before_routes="$ROUTE_CALLS"
REQUEST_METHOD=GET QUERY_STRING='action=inventory.batches&supplier_id=all' CONTENT_LENGTH=0
SESSION_REQUIRED_RC=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == $((before_session+1)) && "$ROUTE_CALLS" == $((before_routes+1)) ]] || fail 'Batch directory must be dispatched as a protected GET'
pass 'Batch directory GET is connected to the central router and session-protected'

before_session="$SESSION_CALLS"; before_routes="$ROUTE_CALLS"
REQUEST_METHOD=GET QUERY_STRING='action=inventory.batch_detail&id=12' CONTENT_LENGTH=0
SESSION_REQUIRED_RC=0
api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == $((before_session+1)) && "$ROUTE_CALLS" == $((before_routes+1)) ]] || fail 'Batch detail must be dispatched as a protected GET'
pass 'Batch detail GET is connected to the central router and session-protected'

before_routes="$ROUTE_CALLS"; before_session="$SESSION_CALLS"
REQUEST_METHOD=POST QUERY_STRING='action=inventory.batches' CONTENT_TYPE=application/json CONTENT_LENGTH=0
api_main
[[ "$EMITTED_STATUS" == 405 && "$ROUTE_CALLS" == "$before_routes" && "$SESSION_CALLS" == "$before_session" ]] || fail 'Batch directory must reject mutation methods before dispatch'
pass 'Batch directory is read-only and rejects POST requests'

printf 'PASS: seluruh pengujian API router selesai.\n'
