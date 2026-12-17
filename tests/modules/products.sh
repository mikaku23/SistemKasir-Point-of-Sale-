#!/bin/bash
# Isolated Products tests. The database adapter is mocked; no real DB is changed.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$1"; }

TEST_PRODUCT='{"id":7,"product_code":"TEST-07","name":"Produk Uji","price":12500,"stock":8,"min_stock":2,"is_active":1,"created_at":"2026-12-02 10:00:00","updated_at":"2026-12-02 10:00:00"}'
TEST_CREATED_PRODUCT='{"id":8,"product_code":"CREATED-01","name":"Produk Baru","price":15000,"stock":0,"min_stock":4,"is_active":1,"created_at":"2026-12-02 10:00:00","updated_at":"2026-12-02 10:00:00"}'
TEST_LIST_JSON='[]'
TEST_DUPLICATE_RESULT=0
TEST_RACE_DUPLICATE=0
TEST_INSERT_FAIL=0
TEST_UPDATE_FAIL=0
TEST_DB_FAIL_DUPCHECK=0
TEST_SELECT_FAIL=0
TEST_SELECT_EMPTY=0
TEST_LIST_FAIL=0
TEST_INSERT_ATTEMPT=0
TEST_DUPCHECK_CALLS=0
TEST_SQL_LOG_FILE="$(mktemp)"
trap 'rm -f "$TEST_SQL_LOG_FILE"' EXIT
: > "$TEST_SQL_LOG_FILE"

# Test doubles for lib/core/db.sh. SQL is recorded so business boundaries can
# be asserted without requiring credentials or a running MySQL/MariaDB server.
db_escape() {
    local value="${1-}"
    value="${value//\\/\\\\}"
    value="${value//\'/\\\'}"
    value="${value//$'\n'/\\n}"
    value="${value//$'\r'/\\r}"
    value="${value//$'\t'/\\t}"
    value="${value//$'\032'/\\Z}"
    printf '%s' "$value"
}

db_query() {
    local sql="${1-}"
    printf '%s\n' "$sql" >> "$TEST_SQL_LOG_FILE"
    case "$sql" in
        *'SELECT EXISTS(SELECT 1 FROM products WHERE product_code='*)
            TEST_DUPCHECK_CALLS=$((TEST_DUPCHECK_CALLS + 1))
            if [[ "$TEST_DB_FAIL_DUPCHECK" == 1 ]]; then return 1; fi
            if [[ "$TEST_RACE_DUPLICATE" == 1 && "$TEST_INSERT_ATTEMPT" == 1 ]]; then printf '1';
            else printf '%s' "$TEST_DUPLICATE_RESULT"; fi
            ;;
        *'INSERT INTO products ('*)
            TEST_INSERT_ATTEMPT=1
            [[ "$TEST_INSERT_FAIL" == 0 ]] || return 1
            ;;
        *'SELECT JSON_OBJECT('*'FROM products WHERE id = '* )
            [[ "$TEST_SELECT_FAIL" == 0 ]] || return 1
            [[ "$TEST_SELECT_EMPTY" == 0 ]] || return 0
            printf '%s\n' "$TEST_PRODUCT"
            ;;
        *'SELECT JSON_OBJECT('"'"'id'"'"',id'*'FROM products WHERE product_code='*)
            [[ "$TEST_SELECT_FAIL" == 0 ]] || return 1
            printf '%s\n' "$TEST_CREATED_PRODUCT"
            ;;
        *'SELECT is_active FROM products WHERE id='*)
            [[ "$TEST_SELECT_FAIL" == 0 ]] || return 1
            [[ "$TEST_SELECT_EMPTY" == 0 ]] || return 0
            jq -r '.is_active' <<< "$TEST_PRODUCT"
            ;;
        *"SELECT CONCAT(is_active,'|'"*)
            [[ "$TEST_SELECT_FAIL" == 0 ]] || return 1
            if [[ "$TEST_SELECT_EMPTY" == 1 ]]; then return 0; fi
            printf '%s|%s' "$(jq -r '.is_active' <<< "$TEST_PRODUCT")" "$(jq -r '.stock' <<< "$TEST_PRODUCT")"
            ;;
        *'SELECT COALESCE(JSON_ARRAYAGG('* )
            [[ "$TEST_LIST_FAIL" == 0 ]] || return 1
            printf '%s\n' "$TEST_LIST_JSON"
            ;;
        *'UPDATE products SET product_code='*)
            [[ "$TEST_UPDATE_FAIL" == 0 ]] || return 1
            TEST_PRODUCT='{"id":7,"product_code":"TEST-07","name":"Produk Ubah","price":13000,"stock":8,"min_stock":5,"is_active":1,"created_at":"2026-12-02 10:00:00","updated_at":"2026-12-02 10:05:00"}'
            ;;
        *'UPDATE products SET is_active=0 WHERE id='*)
            [[ "$TEST_UPDATE_FAIL" == 0 ]] || return 1
            TEST_PRODUCT="$(jq -c '.is_active = 0' <<< "$TEST_PRODUCT")"
            ;;
        *'UPDATE products SET is_active=1 WHERE id='*)
            [[ "$TEST_UPDATE_FAIL" == 0 ]] || return 1
            TEST_PRODUCT="$(jq -c '.is_active = 1' <<< "$TEST_PRODUCT")"
            ;;
        *) printf 'Unexpected SQL in Products test: %s\n' "$sql" >&2; return 1 ;;
    esac
}

api_set_success() { API_STATUS=200; API_MESSAGE="$1"; API_DATA="${2:-null}"; }
api_set_error() { API_STATUS="$1"; API_MESSAGE="$2"; API_DATA="${3:-null}"; }
api_query_param() {
    case "$1" in
        id) [[ -n "${API_Q_ID:-}" ]] || return 1; printf '%s' "$API_Q_ID" ;;
        search) [[ -n "${API_Q_SEARCH:-}" ]] || return 1; printf '%s' "$API_Q_SEARCH" ;;
        status) [[ -n "${API_Q_STATUS:-}" ]] || return 1; printf '%s' "$API_Q_STATUS" ;;
        low_stock) [[ -n "${API_Q_LOW_STOCK:-}" ]] || return 1; printf '%s' "$API_Q_LOW_STOCK" ;;
        *) return 1 ;;
    esac
}

source "$ROOT/lib/modules/products.sh"
source "$ROOT/lib/modules/products.sh"  # source guard must make repeated loads safe
source "$ROOT/lib/api/routes/products.sh"
source "$ROOT/lib/api/routes/products.sh"

expect_rc() {
    local expected="$1" label="$2" actual
    shift 2
    if "$@" >/dev/null 2>&1; then fail "$label (expected rc $expected, got 0)"; else actual=$?; fi
    [[ "$actual" == "$expected" ]] || fail "$label (expected rc $expected, got $actual)"
    pass "$label"
}

# Business validation and database dependency.
[[ "$(product__normalize_uint 00042 50)" == 42 ]] || fail 'Unsigned integer normalizes leading zeroes'
[[ "$(product__normalize_uint 0000 50)" == 0 ]] || fail 'All-zero unsigned input normalizes to zero'
[[ "$(product__normalize_uint 9007199254740991 9007199254740991)" == 9007199254740991 ]] || fail 'Accept exact maximum safe integer'
pass 'Unsigned integer normalization is exact and handles leading zeroes'
expect_rc 1 'Reject empty product code' product_create '' 'Nama' 1000 0
expect_rc 1 'Reject whitespace-only product name' product_create 'KODE-1' '   ' 1000 0
expect_rc 1 'Reject control characters in name' product_create 'KODE-1' $'Nama\nPalsu' 1000 0
expect_rc 1 'Reject product code beyond VARCHAR(40)' product_create "$(printf 'A%.0s' {1..41})" 'Nama' 1000 0
expect_rc 1 'Reject name beyond VARCHAR(120)' product_create 'KODE-1' "$(printf 'N%.0s' {1..121})" 1000 0
expect_rc 1 'Reject zero selling price' product_create 'KODE-1' 'Nama' 0 0
expect_rc 1 'Reject negative selling price' product_create 'KODE-1' 'Nama' -10 0
expect_rc 1 'Reject decimal selling price' product_create 'KODE-1' 'Nama' 10.5 0
expect_rc 1 'Reject price above Number.MAX_SAFE_INTEGER for exact Web/CLI parity' product_create 'KODE-1' 'Nama' 9007199254740992 0
expect_rc 1 'Reject INT UNSIGNED overflow min_stock' product_create 'KODE-1' 'Nama' 1000 4294967296

# Create: stock must be zero; text is SQL-escaped; duplicate and race handling.
TEST_DUPLICATE_RESULT=0; TEST_RACE_DUPLICATE=0; TEST_INSERT_FAIL=0; TEST_INSERT_ATTEMPT=0
created="$(product_create "CODE-O'R" "Nama O'Reilly" 15000 4)"
jq -e '.id == 8 and .stock == 0 and .price == 15000' >/dev/null <<< "$created" || fail 'Create returns valid JSON object with stock=0'
insert_sql="$(grep 'INSERT INTO products' "$TEST_SQL_LOG_FILE" | tail -n 1)"
[[ "$insert_sql" == *"CODE-O\\'R"* && "$insert_sql" == *"Nama O\\'Reilly"* && "$insert_sql" == *",15000,0,4,1);"* ]] || fail 'Create SQL escapes text and forces stock=0'
pass 'Create returns JSON; SQL escaping and stock=0 are enforced'

TEST_DUPLICATE_RESULT=1; TEST_INSERT_ATTEMPT=0
expect_rc 4 'Reject duplicate product code' product_create 'TEST-07' 'Nama Lain' 10000 1

TEST_DUPLICATE_RESULT=0; TEST_RACE_DUPLICATE=1; TEST_INSERT_FAIL=1; TEST_INSERT_ATTEMPT=0
expect_rc 4 'Map concurrent unique-key collision to duplicate return code' product_create 'RACE-1' 'Nama Race' 10000 1
TEST_RACE_DUPLICATE=0; TEST_INSERT_FAIL=0; TEST_INSERT_ATTEMPT=0

# List and search filters.
TEST_LIST_JSON='[]'; : > "$TEST_SQL_LOG_FILE"
list_json="$(product_list active 'Kopi' 1)"
jq -e 'type == "array" and length == 0' >/dev/null <<< "$list_json" || fail 'Empty list must be JSON []'
list_sql="$(grep 'SELECT COALESCE(JSON_ARRAYAGG' "$TEST_SQL_LOG_FILE" | tail -n 1)"
[[ "$list_sql" == *'is_active=1'* && "$list_sql" == *'LOCATE('* && "$list_sql" == *'stock <= min_stock'* ]] || fail 'List filters active/search/low_stock'
pass 'List returns [] for empty results and applies status/search/low-stock filters'
expect_rc 1 'Reject invalid product status filter' product_list deleted
expect_rc 1 'Reject invalid low-stock flag' product_list active '' yes
expect_rc 1 'Reject control character in search' product_list active $'bad\tsearch'
TEST_LIST_FAIL=1
expect_rc 2 'Return database error for product list failure' product_list active
TEST_LIST_FAIL=0

# Find by ID, not-found semantics, and substring search.
TEST_SELECT_EMPTY=0
found="$(product_find --id 7)"
jq -e '.id == 7' >/dev/null <<< "$found" || fail 'Find by ID returns JSON object'
pass 'Find by ID returns one product object'
TEST_SELECT_EMPTY=1
expect_rc 1 'Reject zero product ID' product_find --id 0
expect_rc 1 'Reject zero product ID during update' product_update 0 TEST-07 Nama 1000 1
expect_rc 1 'Reject zero product ID during delete' product_delete 0
expect_rc 3 'Return 3 when product ID does not exist' product_find --id 999
expect_rc 3 'Return 3 when updating a missing product' product_update 999 TEST-99 'Tidak Ada' 1000 1
TEST_SELECT_EMPTY=0
TEST_LIST_JSON='[]'; : > "$TEST_SQL_LOG_FILE"
searched="$(product_find --search Kopi all)"
jq -e 'type == "array"' >/dev/null <<< "$searched" || fail 'Search returns JSON array'
search_sql="$(grep 'SELECT COALESCE(JSON_ARRAYAGG' "$TEST_SQL_LOG_FILE" | tail -n 1)"
grep -q 'LOCATE(' <<< "$search_sql" || fail 'Search must use substring matching'
pass 'Search uses substring matching and returns a JSON array'
TEST_LIST_FAIL=1
expect_rc 2 'Return database error for product search failure' product_find --search Kopi
TEST_LIST_FAIL=0

# Update: price/min_stock may change; stock must never be part of UPDATE.
TEST_DUPLICATE_RESULT=0; : > "$TEST_SQL_LOG_FILE"
updated="$(product_update 7 TEST-07 'Produk Ubah' 13000 5)"
jq -e '.id == 7 and .price == 13000 and .stock == 8' >/dev/null <<< "$updated" || fail 'Update returns updated fields and retained stock'
update_sql="$(grep 'UPDATE products SET product_code=' "$TEST_SQL_LOG_FILE" | tail -n 1)"
[[ "$update_sql" == *'price=13000'* && "$update_sql" == *'min_stock=5'* && "$update_sql" != *',stock='* && "$update_sql" != *'is_active='* ]] || fail 'Update must not change stock or active status'
pass 'Update changes master fields without changing stock or is_active'
TEST_DUPLICATE_RESULT=1
expect_rc 4 'Reject duplicate code during update' product_update 7 OTHER 'Nama' 13000 5
TEST_DUPLICATE_RESULT=0; TEST_UPDATE_FAIL=1
expect_rc 2 'Return database error when product update fails' product_update 7 TEST-07 'Nama' 13000 5
TEST_UPDATE_FAIL=0
expect_rc 1 'Reject zero price during update' product_update 7 TEST-07 'Nama' 0 5

# Soft delete: products with stock cannot be hidden; zero-stock items can be soft-deleted.
TEST_UPDATE_FAIL=0; TEST_PRODUCT="$(jq -c '.stock=8|.is_active=1' <<< "$TEST_PRODUCT")"
expect_rc 3 'Reject soft delete while stock remains' product_delete 7
TEST_PRODUCT="$(jq -c '.stock=0|.is_active=1' <<< "$TEST_PRODUCT")"; : > "$TEST_SQL_LOG_FILE"
deleted="$(product_delete 7)"
jq -e '.id == 7 and .is_active == 0' >/dev/null <<< "$deleted" || fail 'Delete returns retained row marked inactive'
delete_sql="$(grep 'UPDATE products SET is_active=0' "$TEST_SQL_LOG_FILE" | tail -n 1)"
[[ -n "$delete_sql" ]] || fail 'Soft delete UPDATE missing'
[[ "$delete_sql" != *'DELETE FROM products'* ]] || fail 'Permanent DELETE is forbidden'
pass 'Delete is a soft delete and retains the product row'
# Restore is explicit and only applies to soft-deleted rows.
TEST_PRODUCT="$(jq -c '.is_active=0|.stock=0' <<< "$TEST_PRODUCT")"
restored="$(product_restore 7)"
jq -e '.id == 7 and .is_active == 1' >/dev/null <<< "$restored" || fail 'Restore returns product as active'
grep -q 'UPDATE products SET is_active=1' "$TEST_SQL_LOG_FILE" || fail 'Restore must use UPDATE is_active=1'
pass 'Restore reactivates an existing soft-deleted product'
# Command substitution runs the mock in a subshell; mirror the successful DB state.
TEST_PRODUCT="$(jq -c '.is_active=1|.stock=0' <<< "$TEST_PRODUCT")"
TEST_SELECT_EMPTY=1
expect_rc 3 'Return not-found code for missing product delete' product_delete 999
TEST_SELECT_EMPTY=0
TEST_UPDATE_FAIL=1
expect_rc 2 'Return database error when soft delete update fails' product_delete 7
TEST_UPDATE_FAIL=0

# Database failures must remain distinguishable from invalid input.
TEST_DB_FAIL_DUPCHECK=1
expect_rc 2 'Return database error for duplicate-check failure' product_create 'DB-FAIL' 'Nama' 1000 0
TEST_DB_FAIL_DUPCHECK=0
TEST_SELECT_FAIL=1
expect_rc 2 'Return database error for SELECT failure' product_find --id 7
TEST_SELECT_FAIL=0

# API GET/POST route contracts. The central router must enforce session + CSRF.
API_METHOD=GET; API_STATUS=0; API_Q_STATUS=active; API_Q_SEARCH=''; API_Q_LOW_STOCK=0
api_route_products_list
[[ "$API_STATUS" == 200 ]] || fail 'products.list GET must return 200'
jq -e 'type == "array"' >/dev/null <<< "$API_DATA" || fail 'products.list data must be array'
pass 'API products.list route returns array envelope data'

API_METHOD=POST; API_STATUS=0; API_JSON='{"product_code":"WEB-01","name":"Produk Web","price":12000,"min_stock":2}'
TEST_DUPLICATE_RESULT=0; TEST_INSERT_FAIL=0; TEST_INSERT_ATTEMPT=0
api_route_products_create
[[ "$API_STATUS" == 200 ]] || fail 'products.create valid POST must return 200'
jq -e '.id == 8 and .stock == 0' >/dev/null <<< "$API_DATA" || fail 'products.create response data must be object with stock=0'
pass 'API products.create validates JSON and returns created object'

API_STATUS=0; API_JSON='{"product_code":"WEB-02","name":"Harga Nol","price":0,"min_stock":2}'
api_route_products_create
[[ "$API_STATUS" == 422 ]] || fail 'products.create must reject price zero with 422'
API_STATUS=0; API_JSON='{"product_code":"WEB-02","name":"Harga Pecahan","price":12.5,"min_stock":2}'
api_route_products_create
[[ "$API_STATUS" == 422 ]] || fail 'products.create must reject non-integer price with 422'
API_STATUS=0; API_JSON='{"product_code":"WEB-03","name":"Bad\u0000Name","price":12000,"min_stock":2}'
api_route_products_create
[[ "$API_STATUS" == 422 ]] || fail 'products.create must reject NUL before Bash extraction'
API_STATUS=0; API_JSON='{"product_code":"WEB-01","name":"Produk Web","price":12000,"min_stock":2}'
TEST_DUPLICATE_RESULT=1
api_route_products_create
[[ "$API_STATUS" == 409 ]] || fail 'products.create duplicate must return 409'
TEST_DUPLICATE_RESULT=0
pass 'API rejects zero/decimal price and maps duplicate code to 409'

API_METHOD=POST; API_STATUS=0; API_JSON='{"id":7,"product_code":"TEST-07","name":"Update Web","price":14000,"min_stock":3}'
TEST_DUPLICATE_RESULT=0
api_route_products_update
[[ "$API_STATUS" == 200 ]] || fail 'products.update valid POST must return 200'
pass 'API products.update delegates to business function'

API_METHOD=POST; API_STATUS=0; API_JSON='{"id":7}'
api_route_products_delete
[[ "$API_STATUS" == 200 ]] || fail 'products.delete valid POST must return 200'
pass 'API products.delete performs soft delete'

API_METHOD=GET; API_STATUS=0; API_Q_ID=7; API_Q_SEARCH=''
api_route_products_find
[[ "$API_STATUS" == 200 ]] || fail 'products.find by ID must return 200'
API_STATUS=0; API_Q_ID=''; API_Q_SEARCH='Kopi'; API_Q_STATUS=all
api_route_products_find
[[ "$API_STATUS" == 200 ]] || fail 'products.find by search must return 200'
API_STATUS=0; API_Q_ID=7; API_Q_SEARCH='Kopi'
api_route_products_find
[[ "$API_STATUS" == 422 ]] || fail 'products.find must reject id + search together'
pass 'API products.find supports ID/search and rejects ambiguous parameters'

API_METHOD=POST; API_STATUS=0
api_route_products_list
[[ "$API_STATUS" == 405 ]] || fail 'GET-only list route must reject POST'
pass 'API route enforces HTTP method contract'

printf '\nAll isolated Products tests passed.\n'
