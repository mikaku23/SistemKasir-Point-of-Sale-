#!/bin/bash
# Inventory API body handling tests, including explicit expiry_days from the GUI.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail(){ printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass(){ printf 'PASS: %s\n' "$1"; }
source "$ROOT/lib/api/routes/inventory.sh"
LOG="$(mktemp)"; trap 'rm -f "$LOG"' EXIT
API_METHOD=POST API_STATUS=200 API_MESSAGE='' API_DATA='null' SESSION_USER_ID=7
api_set_success(){ API_STATUS=200; API_MESSAGE="$1"; API_DATA="$2"; }
api_set_error(){ API_STATUS="$1"; API_MESSAGE="$2"; API_DATA='null'; }
inventory_add(){ printf '%s\n' "$@" > "$LOG"; printf '{"ok":true}'; }

API_JSON='{"product_id":12,"quantity":4,"unit_cost":2500,"supplier_id":3,"expiry_days":45,"notes":"Pembelian supplier"}'
api_route_inventory_add
[[ "$API_STATUS" == 200 ]] || fail 'inventory.add API route should succeed'
mapfile -t args < "$LOG"
[[ "${args[0]}" == 7 && "${args[1]}" == 12 && "${args[2]}" == 4 && "${args[3]}" == 2500 && "${args[4]}" == 45 && "${args[5]}" == 'Pembelian supplier' && "${args[6]}" == IN && "${args[7]}" == 3 ]] || fail 'GUI-supplied expiry_days and supplier_id must reach Bash business logic unchanged'
pass 'Inventory API passes supplier_id and explicit expiry_days to Bash'

API_JSON='{"product_id":12,"quantity":4,"unit_cost":2500,"supplier_id":3,"notes":"Default expiry"}'
api_route_inventory_add
mapfile -t args < "$LOG"
[[ "${args[4]}" == 365 ]] || fail 'Missing expiry_days must use documented 365-day default'
pass 'Inventory API applies 365-day default only when expiry_days is absent'

printf 'PASS: seluruh pengujian handler API Inventory selesai.\n'
