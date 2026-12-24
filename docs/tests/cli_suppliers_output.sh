#!/bin/bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fail(){ printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass(){ printf 'PASS: %s\n' "$1"; }

source "$ROOT/cli/modules/suppliers.sh"
supplier_detail() {
    cat <<'JSON'
{"id":1,"supplier_code":"SPL29842","name":"KC Kuala Simpang","contact_person":"Haliq","phone":"082232497702","email":"supplier@example.com","address":"Medan Merdeka, Kuala Simpang","notes":"Pemasok utama barang kebutuhan toko","is_active":1,"batch_count":1,"received_units":20,"remaining_units":20,"purchase_value":20000,"recent_receipts":[{"batch_id":4,"batch_code":"BATCH-0004-001-001-261217","product_code":"BRG001","product_name":"Indomie Goreng","quantity_received":20,"quantity_remaining":20,"unit_cost":"1000.000000","purchase_value":20000,"received_at":"2026-12-17 20:50:12","expires_on":"2027-12-17"}]}
JSON
}
output="$(printf '1\n' | cli_suppliers__detail 2>&1)"
for expected in \
    'DETAIL SUPPLIER' \
    'PROFIL SUPPLIER' \
    'RINGKASAN PENERIMAAN' \
    'RIWAYAT PENERIMAAN TERBARU' \
    'KC Kuala Simpang' \
    'Total nilai pembelian     : Rp20.000' \
    '1. BATCH-0004-001-001-261217' \
    '20 unit diterima | 20 unit tersisa' \
    'Modal         : Rp1.000/unit | Nilai batch Rp20.000' \
    'Kedaluwarsa   : 2027-12-17'; do
    grep -Fq "$expected" <<< "$output" || fail "detail supplier missing/malformed: $expected"
done
pass 'Supplier CLI detail is grouped, readable, and formats batch values as IDR'
printf 'PASS: supplier CLI output tests complete.\n'
