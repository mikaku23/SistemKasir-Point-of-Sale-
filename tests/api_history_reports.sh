#!/bin/bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/core/config.sh"
source "$ROOT/lib/core/response.sh"
source "$ROOT/lib/api/router.sh"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$1"; }
SESSION_CALLS=0 ROUTE_CALLS=0
api_require_session() { SESSION_CALLS=$((SESSION_CALLS+1)); return 0; }
api_require_csrf() { return 0; }
api_route_history_list() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'history list' '[]'; }
api_route_history_detail() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'history detail' '{}'; }
api_route_reports_daily() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'daily report' '{}'; }
api_route_reports_summary() { ROUTE_CALLS=$((ROUTE_CALLS+1)); api_set_success 'report' '{}'; }
api_emit() { EMITTED_STATUS="$API_STATUS"; }

REQUEST_METHOD=GET QUERY_STRING='action=history.list' CONTENT_LENGTH=0; api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == 1 && "$ROUTE_CALLS" == 1 ]] || fail 'history.list must be protected by session'
pass 'history.list requires authenticated session'
REQUEST_METHOD=GET QUERY_STRING='action=history.detail&id=1' CONTENT_LENGTH=0; api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == 2 && "$ROUTE_CALLS" == 2 ]] || fail 'history.detail must be protected by session'
pass 'history.detail requires authenticated session'
REQUEST_METHOD=GET QUERY_STRING='action=reports.daily' CONTENT_LENGTH=0; api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == 3 && "$ROUTE_CALLS" == 3 ]] || fail 'reports.daily must be protected by session'
pass 'reports.daily requires authenticated session'
REQUEST_METHOD=GET QUERY_STRING='action=reports.summary' CONTENT_LENGTH=0; api_main
[[ "$EMITTED_STATUS" == 200 && "$SESSION_CALLS" == 4 && "$ROUTE_CALLS" == 4 ]] || fail 'reports.summary must be protected by session'
REQUEST_METHOD=POST QUERY_STRING='action=history.list' CONTENT_TYPE=application/json CONTENT_LENGTH=0; api_main
[[ "$EMITTED_STATUS" == 405 && "$ROUTE_CALLS" == 4 ]] || fail 'history.list must reject POST'
REQUEST_METHOD=POST QUERY_STRING='action=reports.summary' CONTENT_TYPE=application/json CONTENT_LENGTH=0; api_main
[[ "$EMITTED_STATUS" == 405 && "$ROUTE_CALLS" == 4 ]] || fail 'reports.summary must reject POST'
pass 'Read-only History and Reports endpoints reject mutation methods'
printf 'PASS: pengujian routing History/Reports selesai.\n'
