#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fail(){ printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass(){ printf 'PASS: %s\n' "$1"; }
source "$ROOT/lib/core/format.sh"

[[ "$(mini_pos_code_value '')" == '0' ]] || fail 'empty code must display 0'
[[ "$(mini_pos_code_value '-')" == '0' ]] || fail 'hyphen code placeholder must display 0'
[[ "$(mini_pos_code_value '—')" == '0' ]] || fail 'em dash code placeholder must display 0'
[[ "$(mini_pos_code_value 'null')" == '0' ]] || fail 'null code must display 0'
[[ "$(mini_pos_code_value '   ')" == '0' ]] || fail 'whitespace-only code must display 0'
[[ "$(mini_pos_code_value 'BRG-26-003')" == 'BRG-26-003' ]] || fail 'real product code must remain unchanged'
[[ "$(mini_pos_code_pair 'BRG-26-003' '')" == 'BRG-26-003 — 0' ]] || fail 'empty paired label must display code — 0'
pass 'Shared CLI code formatter uses zero for missing identifier/code values'

source "$ROOT/cli/modules/suppliers.sh"
supplier_list(){
    printf '%s\n' '[{"id":0,"supplier_code":"","name":"","contact_person":null,"phone":null,"is_active":1}]'
}
list_output="$(cli_suppliers__list active 2>&1)"
grep -Fq '0     0' <<< "$list_output" || fail 'supplier list must show zero for missing ID/code'
grep -Fq '0' <<< "$list_output" || fail 'supplier list must show zero for missing name'
pass 'Supplier CLI list uses zero for missing identifiers and code labels'

source "$ROOT/cli/modules/products.sh"
product_output="$(cli_products__render_array '[{"id":null,"product_code":"","name":"","price":0,"final_price":0,"stock":0,"min_stock":0,"is_active":1}]' active 2>&1)"
grep -Eq '^0[[:space:]]+0[[:space:]]+0[[:space:]]+' <<< "$product_output" || fail 'product CLI table must display zero for missing ID/code/name'
pass 'Product CLI table uses zero for missing ID, product code, and name'

source "$ROOT/cli/modules/inventory.sh"
inventory_output="$(cli_inventory__render_list '[{"id":null,"product_code":"","name":"","stock":0,"min_stock":0,"average_cost":null,"stock_value":0,"next_expiry":null,"days_to_expiry":null}]' 2>&1)"
grep -Eq '^0[[:space:]]+0[[:space:]]+0[[:space:]]+' <<< "$inventory_output" || fail 'inventory CLI table must display zero for missing ID/code/name'
pass 'Inventory CLI table uses zero for missing ID, product code, and name'
printf 'PASS: missing-code display v6.1 tests complete.\n'
