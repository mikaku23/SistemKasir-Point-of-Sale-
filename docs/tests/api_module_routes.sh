#!/bin/bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/core/config.sh"
source "$ROOT/lib/core/response.sh"
source "$ROOT/lib/api/router.sh"
source "$ROOT/lib/api/routes/history.sh"
source "$ROOT/lib/api/routes/reports.sh"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$1"; }
LOG_FILE="$(mktemp)"
trap 'rm -f "$LOG_FILE"' EXIT
history_list() { printf '%s\n' "$*" > "$LOG_FILE"; printf '[{"id":9,"invoice_number":"INV-9"}]'; }
history_detail() { [[ "$1" == 9 ]] || return 3; printf '{"id":9,"invoice_number":"INV-9","items":[]}'; }
report_daily() { printf '{"date":"%s","sales_total":20000,"transaction_count":1,"items_sold":2}' "${1:-2026-12-16}"; }
reports_summary() { printf '{"date_from":"%s","date_to":"%s","revenue":20000,"transaction_count":1}' "$1" "$2"; }

API_METHOD=GET QUERY_STRING='date_from=2026-12-01&date_to=2026-12-16&invoice_search=INV-&limit=30'
api_route_history_list
jq -e '.ok == true and .data[0].id == 9' >/dev/null <<< "$API_BODY" || fail 'History list route response invalid'
[[ "$(cat "$LOG_FILE")" == '2026-12-01 2026-12-16 INV- 30' ]] || fail 'History list route did not pass canonical filter arguments'
pass 'History list route maps canonical query contract to business function'

API_METHOD=GET QUERY_STRING='id=9'
api_route_history_detail
jq -e '.ok == true and .data.invoice_number == "INV-9"' >/dev/null <<< "$API_BODY" || fail 'History detail route response invalid'
pass 'History detail route returns immutable transaction detail'

API_METHOD=GET QUERY_STRING='date=2026-12-16'
api_route_reports_daily
jq -e '.ok == true and .data.date == "2026-12-16" and .data.sales_total == 20000' >/dev/null <<< "$API_BODY" || fail 'Reports daily route response invalid'
pass 'Reports daily route follows report_daily contract'

API_METHOD=GET QUERY_STRING='date_from=2026-12-01&date_to=2026-12-16'
api_route_reports_summary
jq -e '.ok == true and .data.revenue == 20000' >/dev/null <<< "$API_BODY" || fail 'Reports summary route response invalid'
pass 'Reports period route maps date range'

API_METHOD=POST QUERY_STRING=''
api_route_history_list
[[ "$API_STATUS" == 405 ]] || fail 'History route must be GET only'
API_METHOD=POST
api_route_reports_daily
[[ "$API_STATUS" == 405 ]] || fail 'Reports route must be GET only'
pass 'Direct History/Reports routes reject non-GET methods'
printf 'PASS: pengujian API module routes selesai.\n'
