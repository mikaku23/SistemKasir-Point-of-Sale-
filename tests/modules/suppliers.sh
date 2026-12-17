#!/bin/bash
# Isolated v6 Supplier tests: generated SUP codes, receipt detail and CRUD.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
fail(){ printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass(){ printf 'PASS: %s\n' "$1"; }
SQL_LOG="$(mktemp)"; trap 'rm -f "$SQL_LOG"' EXIT
SUPPLIER_JSON='{"id":7,"supplier_code":"SUP-26-007","name":"Supplier Test","is_active":1,"batch_count":2,"received_units":20,"remaining_units":15,"purchase_value":1200000,"recent_receipts":[]}'
DB_FAIL=0

db_escape(){ local v="${1-}"; v="${v//\\/\\\\}"; v="${v//\'/\\\'}"; printf '%s' "$v"; }
db_query(){
  local sql="$1"; printf '%s\n' "$sql" >> "$SQL_LOG"; [[ "$DB_FAIL" == 0 ]] || return 1
  case "$sql" in
    *'SELECT COALESCE(JSON_ARRAYAGG(JSON_OBJECT('*'FROM ('*) printf '[]\n' ;;
    *'SELECT JSON_OBJECT('*'FROM suppliers s WHERE s.id='*) printf '%s\n' "$SUPPLIER_JSON" ;;
    *'SELECT COUNT(*) FROM suppliers WHERE id='*) printf '1' ;;
    *'UPDATE suppliers SET name='*) SUPPLIER_JSON="$(jq -c '.name="Supplier Test Baru"' <<< "$SUPPLIER_JSON")" ;;
    *'UPDATE suppliers SET is_active='*) SUPPLIER_JSON="$(jq -c '.is_active=0' <<< "$SUPPLIER_JSON")" ;;
    *) printf 'Unexpected SQL: %s\n' "$sql" >&2; return 1 ;;
  esac
}
db_transaction(){ local sql="$1"; printf '%s\n' "$sql" >> "$SQL_LOG"; [[ "$DB_FAIL" == 0 ]] || return 1; printf '%s\n' "$SUPPLIER_JSON"; }
source "$ROOT/lib/modules/suppliers.sh"

listed="$(supplier_list active)"; jq -e 'type=="array"' >/dev/null <<< "$listed" || fail 'supplier_list returns array'
grep -Fq 'ORDER BY s.name,s.id' "$SQL_LOG" || fail 'supplier list ordering is stable'
pass 'Supplier list returns active supplier records in stable order'

: > "$SQL_LOG"; detail="$(supplier_detail 7)"; jq -e '.id==7 and (.recent_receipts|type=="array")' >/dev/null <<< "$detail" || fail 'supplier detail JSON contract'
grep -Fq 'WHERE b.supplier_id=7 ORDER BY b.received_at DESC,b.id DESC LIMIT 10' "$SQL_LOG" || fail 'supplier detail uses validated literal id in derived table'
if grep -Fq 'WHERE b.supplier_id=s.id ORDER BY' "$SQL_LOG"; then fail 'derived table cannot reference outer supplier alias'; fi
pass 'Supplier receipt detail query is compatible with MariaDB derived-table scope'

: > "$SQL_LOG"; created="$(supplier_create 'Supplier Test' 'Kontak' '0812345' 'test@example.com' 'Alamat' 'Catatan')"
jq -e '.id==7 and (.supplier_code|startswith("SUP-"))' >/dev/null <<< "$created" || fail 'supplier create must return automatic SUP code'
create_sql="$(cat "$SQL_LOG")"
[[ "$create_sql" == *"TMP-SUP-"* && "$create_sql" == *"CONCAT('SUP-',DATE_FORMAT(created_at,'%y'),'-'"* && "$create_sql" == *"LPAD(CAST(id AS CHAR),3,'0')"* ]] || fail 'supplier create SQL must generate SUP-YY-ID automatically'
[[ "$create_sql" != *"supplier_code) VALUES ('SUP"* ]] || fail 'manual supplier code must not be inserted'
pass 'Supplier code is generated transactionally as SUP-YY-ID'

: > "$SQL_LOG"; updated="$(supplier_update 7 'Supplier Test Baru' '' '' '' '' '')"
jq -e '.id==7' >/dev/null <<< "$updated" || fail 'supplier update response'
update_sql="$(grep 'UPDATE suppliers SET name=' "$SQL_LOG" | tail -n1)"
[[ -n "$update_sql" && "$update_sql" != *'supplier_code='* ]] || fail 'supplier code must be immutable on update'
pass 'Supplier update preserves automatically generated supplier code'
supplier_set_active 7 0 >/dev/null || fail 'supplier soft delete'
grep -Fq 'UPDATE suppliers SET is_active=0' "$SQL_LOG" || fail 'supplier soft-delete SQL'
pass 'Supplier deactivation preserves batch/receipt history'

if supplier_create 'Bad Email' '' '' 'not-an-email' '' '' >/dev/null 2>&1; then fail 'invalid supplier email must be rejected'; fi
pass 'Supplier input validation rejects malformed email'
printf 'PASS: seluruh pengujian Supplier v6.1 selesai.\n'
