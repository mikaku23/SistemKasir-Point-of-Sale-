#!/bin/bash
# Supplier API routes validate payloads and delegate generated code to the module.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail(){ printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass(){ printf 'PASS: %s\n' "$1"; }
source "$ROOT/lib/api/routes/suppliers.sh"
API_STATUS=200 API_MESSAGE='' API_DATA='null' API_JSON='{}'
api_set_success(){ API_STATUS=200; API_MESSAGE="$1"; API_DATA="$2"; }
api_set_error(){ API_STATUS="$1"; API_MESSAGE="$2"; API_DATA='null'; }
api_query_param(){ case "$1" in status) printf '%s' 'active' ;; search) printf '%s' '' ;; id) printf '%s' "${API_QUERY_ID:-7}" ;; *) return 1 ;; esac; }
SUPPLIER_LOG="$(mktemp)"; trap 'rm -f "$SUPPLIER_LOG"' EXIT
supplier_list(){ printf 'list:%s:%s\n' "$1" "$2" >> "$SUPPLIER_LOG"; printf '[]'; }
supplier_detail(){ printf 'detail:%s\n' "$1" >> "$SUPPLIER_LOG"; printf '{"id":7,"supplier_code":"SUP-26-007","name":"Supplier Test"}'; }
supplier_create(){ printf 'create:%s\n' "$*" >> "$SUPPLIER_LOG"; printf '{"id":7,"supplier_code":"SUP-26-007","name":"Supplier Test"}'; }
supplier_update(){ printf 'update:%s\n' "$*" >> "$SUPPLIER_LOG"; printf '{"id":7,"supplier_code":"SUP-26-007","name":"Supplier Updated"}'; }
supplier_set_active(){ printf 'active:%s:%s\n' "$1" "$2" >> "$SUPPLIER_LOG"; printf '{"id":7,"is_active":%s}' "$2"; }

api_route_suppliers_list
[[ "$API_STATUS" == 200 ]] && grep -qx 'list:active:' "$SUPPLIER_LOG" || fail 'Supplier list handler'
pass 'Supplier list handler maps filters'
api_route_suppliers_detail
[[ "$API_STATUS" == 200 ]] && grep -qx 'detail:7' "$SUPPLIER_LOG" || fail 'Supplier detail handler'
pass 'Supplier detail handler validates ID'

API_JSON='{"name":"Supplier Test","contact_person":"PIC","phone":"081234","email":"pic@example.com","address":"Alamat","notes":"Catatan"}'
api_route_suppliers_create
[[ "$API_STATUS" == 200 ]] && grep -Fqx 'create:Supplier Test PIC 081234 pic@example.com Alamat Catatan' "$SUPPLIER_LOG" || fail 'Supplier create handler must not accept code as argument'
jq -e '.supplier_code=="SUP-26-007"' >/dev/null <<< "$API_DATA" || fail 'generated supplier code returned from API'
pass 'Supplier create API delegates automatic SUP code generation'

API_JSON='{"id":7,"name":"Supplier Updated","contact_person":"PIC","phone":"081234","email":"pic@example.com","address":"Alamat","notes":"Catatan"}'
api_route_suppliers_update
[[ "$API_STATUS" == 200 ]] && grep -Fqx 'update:7 Supplier Updated PIC 081234 pic@example.com Alamat Catatan' "$SUPPLIER_LOG" || fail 'Supplier update handler must keep code immutable'
pass 'Supplier update API does not accept manual code'

API_JSON='{"id":7}'; api_route_suppliers_delete
[[ "$API_STATUS" == 200 ]] && grep -qx 'active:7:0' "$SUPPLIER_LOG" || fail 'Supplier delete handler'
pass 'Supplier delete performs soft-delete'
API_JSON='{"id":7,"is_active":1}'; api_route_suppliers_status
[[ "$API_STATUS" == 200 ]] && grep -qx 'active:7:1' "$SUPPLIER_LOG" || fail 'Supplier status handler'
pass 'Supplier status supports reactivation'

API_JSON='{"name":"Invalid","email":"not-an-email"}'; api_route_suppliers_create
[[ "$API_STATUS" == 200 ]] || fail 'Email semantic validation is enforced by supplier module; API shape is valid'
# The API route validates string length/control characters, while business logic validates email syntax.
API_JSON='{"name":"Bad\u0000Name"}'; api_route_suppliers_create
[[ "$API_STATUS" == 422 ]] || fail 'Supplier API rejects NUL string'
API_JSON='{"id":7,"is_active":2}'; api_route_suppliers_status
[[ "$API_STATUS" == 422 ]] || fail 'Supplier API rejects invalid status'
pass 'Supplier API rejects malformed payload shapes and invalid active flags'
printf 'PASS: seluruh pengujian handler API Supplier selesai.\n'
