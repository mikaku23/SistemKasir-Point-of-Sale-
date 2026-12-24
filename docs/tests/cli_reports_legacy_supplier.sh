#!/bin/bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/cli/modules/reports.sh"
fail(){ printf 'FAIL: %s\n' "$1" >&2; exit 1; }

CLI_REPORT_JSON='{
  "batch_received_count_period": 1,
  "batch_received_quantity_period": 50,
  "capital_batch_received_period": 2500000,
  "batch_count_lifetime": 1,
  "batch_quantity_received_lifetime": 50,
  "capital_batch_received_lifetime": 2500000,
  "batch_profitability": [{
    "batch_id": 1,
    "product_code": "BRGHaliq08",
    "product_name": "Sepatu",
    "supplier_code": "",
    "supplier_name": "Supplier tidak tercatat (batch historis)",
    "received_at": "2026-12-17 16:00:14",
    "expires_on": "2027-09-08",
    "quantity_received": 50,
    "unit_cost": "50000.000000",
    "initial_batch_value": 2500000,
    "sold_quantity": 50,
    "sales_original": 6000000,
    "promo_discount": 900000,
    "sales_revenue": 5100000,
    "sales_cogs": 2500000,
    "gross_profit": 2600000,
    "manual_out_quantity": 0,
    "manual_out_cost": 0,
    "expired_quantity": 0,
    "expired_cost": 0,
    "adjustment_down_quantity": 0,
    "adjustment_down_cost": 0,
    "remaining_quantity": 0,
    "remaining_value": 0
  }],
  "supplier_receipts": [{
    "batch_id": 8,
    "supplier_code": "SPLTEST",
    "supplier_name": "Supplier Contoh",
    "product_code": "BRGTEST",
    "product_name": "Beras Premium",
    "received_at": "2026-12-17 10:30:00",
    "quantity_received": 10,
    "unit_cost": "25000.000000",
    "purchase_value": 250000,
    "expires_on": "2027-12-17",
    "received_by": "Nisa"
  }],
  "supplier_sales_trace": [{
    "invoice_number": "INV-LEGACY-001",
    "sold_at": "2026-12-17 16:01:38",
    "supplier_code": "",
    "supplier_name": "Supplier tidak tercatat (batch historis)",
    "batch_id": 1,
    "product_code": "BRGHaliq08",
    "product_name": "Sepatu",
    "quantity": 2,
    "sales_unit_price": 100000,
    "allocated_revenue": 200000,
    "unit_cost": "50000.000000",
    "allocated_cogs": 100000,
    "allocated_gross_profit": 100000
  }],
  "batch_sales_revenue_total": 5100000,
  "batch_sales_cogs_total": 2500000,
  "batch_gross_profit_total": 2600000,
  "batch_reconciliation_complete": true,
  "top_products": [],
  "tax_breakdown": [],
  "promo_breakdown": []
}'
output="$(cli_reports__details 2>&1)"
for expected in \
    'Supplier tidak tercatat (batch historis)' \
    'Diterima / kedaluwarsa : 2026-12-17 16:00:14 / 2027-09-08' \
    'Modal awal batch       : 50 unit x Rp50.000 = Rp2.500.000' \
    'Terjual dari batch     : 50 unit' \
    'Penjualan harga asli   : Rp6.000.000' \
    'Potongan promo         : Rp900.000' \
    'Hasil penjualan bersih : Rp5.100.000' \
    'Modal unit terjual/HPP : Rp2.500.000' \
    'KEUNTUNGAN KOTOR BATCH : Rp2.600.000' \
    '[01] PENERIMAAN STOK  |  0' \
    'SPLTEST — Supplier Contoh' \
    'Jumlah diterima              : 10 unit' \
    'Harga beli per unit          : Rp25.000' \
    'Nilai pembelian              : Rp250.000' \
    'Petugas penerima             : Nisa' \
    '[01] ALOKASI PENJUALAN  |  INVOICE INV-LEGACY-001' \
    'Supplier tidak tercatat (batch historis)' \
    'Batch persediaan             : 0' \
    'Jumlah terjual dari batch' \
    'Harga jual bersih per unit' \
    'Penjualan teralokasi         : Rp200.000' \
    'HPP alokasi                  : Rp100.000' \
    'Laba kotor alokasi           : Rp100.000'; do
    grep -Fq "$expected" <<< "$output" || { printf 'FAIL: report supplier layout/field missing: %s\n' "$expected" >&2; printf '%s\n' "$output" >&2; exit 1; }
done
if grep -Fq ' | Supplier tidak tercatat (batch historis) |' <<< "$output"; then fail 'supplier details must not be printed as a long pipe-delimited row'; fi
if grep -Fq 'INV-LEGACY-001 |' <<< "$output"; then fail 'invoice must be presented as a labelled field, not a long pipe-delimited row'; fi
printf 'PASS: supplier receipt and FEFO allocation details use clear labelled blocks; legacy supplier fields remain intact.\n'
