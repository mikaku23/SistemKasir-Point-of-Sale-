#!/bin/bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/cli/modules/inventory.sh"
fail(){ printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass(){ printf 'PASS: %s\n' "$1"; }
inventory_history(){
  [[ "$1" == 1 && "$2" == all && "$3" == 30 ]] || return 1
  cat <<'JSON'
[{"id":11,"created_at":"2026-12-17 20:50:12","movement_type":"IN","product_id":1,"product_code":"BRG-26-001","product_name":"Indomie Goreng","quantity":20,"stock_before":0,"stock_after":20,"batch_code":"BATCH-0004-001-001-261217","unit_cost_snapshot":"1000.000000","cost_total":20000,"supplier_code":"SUP-26-001","supplier_name":"KC Kuala Simpang","username":"Haliq","transaction_id":null,"invoice_number":null,"notes":"Penerimaan dari supplier"},{"id":12,"created_at":"2026-12-17 21:00:00","movement_type":"SALE","product_id":1,"product_code":"BRG-26-001","product_name":"Indomie Goreng","quantity":2,"stock_before":20,"stock_after":18,"batch_code":"BATCH-0004-001-001-261217","unit_cost_snapshot":"1000.000000","cost_total":2000,"supplier_code":"SUP-26-001","supplier_name":"KC Kuala Simpang","username":"Haliq","transaction_id":7,"invoice_number":"INV-261217-0007-123","notes":"Penjualan INV-261217-0007-123"}]
JSON
}
output="$(printf '1\nall\n\n' | cli_inventory__history 2>&1)"
for expected in \
  'RIWAYAT PERGERAKAN STOK' \
  'Batch        : BATCH-0004-001-001-261217' \
  'Modal/unit   : Rp1.000' \
  'Total modal  : Rp20.000' \
  'Supplier     : SUP-26-001 — KC Kuala Simpang' \
  'Barang       : BRG-26-001 — Indomie Goreng' \
  'Admin / Invoice : Haliq / INV-261217-0007-123'; do
  grep -Fq "$expected" <<< "$output" || { printf 'FAIL: missing history value: %s\n%s\n' "$expected" "$output" >&2; exit 1; }
done
if grep -Fq '1000.000000' <<< "$output"; then fail 'raw DECIMAL representation must not be shown'; fi
pass 'CLI inventory history prints generated batch/supplier codes and formats decimal costs as Rupiah'
printf 'PASS: CLI inventory history v6 tests complete.\n'
