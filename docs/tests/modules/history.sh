#!/bin/bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
LOG_FILE="$(mktemp)"
trap 'rm -f "$LOG_FILE"' EXIT
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$1"; }
db_escape() { local v="$1"; v="${v//\\/\\\\}"; v="${v//\'/\\\'}"; printf '%s' "$v"; }
db_query() { printf '%s\n' "$1" > "$LOG_FILE"; printf '[{"id":7,"invoice_number":"INV-7","total":12000}]'; }
transaction_get_detail() { [[ "$1" == 7 ]] || return 3; printf '{"id":7,"invoice_number":"INV-7","items":[]}'; }
source "$ROOT/lib/modules/history.sh"
result="$(history_list 2026-12-01 2026-12-16 INV- 50)" || fail 'History list valid should succeed'
jq -e '.[0].id == 7 and .[0].invoice_number == "INV-7"' >/dev/null <<< "$result" || fail 'History should return JSON array from DB'
grep -q "t.created_at >= '2026-12-01 00:00:00'" "$LOG_FILE" || fail 'History date filter missing'
grep -q "t.invoice_number LIKE '%INV-%'" "$LOG_FILE" || fail 'History invoice filter missing'
pass 'History list applies date/search filters and returns JSON array'
if history_list 2026-02-30 2026-03-01 '' 50 >/dev/null 2>&1; then fail 'Invalid calendar date must be rejected'; fi
pass 'History rejects invalid date before database access'
if history_list 2026-12-10 2026-12-01 '' 50 >/dev/null 2>&1; then fail 'Reversed date range must be rejected'; fi
pass 'History rejects reversed range'
detail="$(history_detail 7)" || fail 'History detail should delegate to transaction detail'
jq -e '.invoice_number == "INV-7"' >/dev/null <<< "$detail" || fail 'History detail payload invalid'
pass 'History detail delegates to immutable transaction snapshot reader'
printf 'PASS: seluruh pengujian History selesai.\n'
