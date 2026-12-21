#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
pass(){ printf 'PASS: %s\n' "$1"; }
fail(){ printf 'FAIL: %s\n' "$1" >&2; exit 1; }
products="$ROOT/lib/modules/products.sh"
suppliers="$ROOT/lib/modules/suppliers.sh"
transactions="$ROOT/lib/modules/transactions.sh"
inventory="$ROOT/lib/modules/inventory.sh"
helper="$ROOT/bin/upgrade-db-v6.sh"
help="$ROOT/web/assets/js/app.js"

# Product/supplier codes are generated from the persisted row ID and creation year.
grep -Fq "CONCAT('BRG-',DATE_FORMAT(created_at,'%y'),'-'" "$products" || fail 'product code generator BRG-YY-ID missing'
grep -Fq "CONCAT('SUP-',DATE_FORMAT(created_at,'%y'),'-'" "$suppliers" || fail 'supplier code generator SUP-YY-ID missing'
pass 'Product and supplier identifiers are generated automatically from IDs'

# New sales code is date + full transaction ID + three random digits.
grep -Fq "CONCAT('INV-',DATE_FORMAT(created_at,'%y%m%d'),'-'" "$transactions" || fail 'invoice date/id code generator missing'
grep -Fq 'FLOOR(RAND()*1000)' "$transactions" || fail 'invoice three-digit random suffix missing'
grep -Fq 'checkout_token' "$transactions" || fail 'checkout verification token missing'
pass 'Invoice identifiers include date, minimum-four-digit ID, and random three-digit suffix'

# Every new stock batch has an immutable generated code; absent supplier is 000.
grep -Fq "CONCAT('BATCH-'" "$inventory" || fail 'batch code generator missing'
grep -Fq "DATE_FORMAT(received_at,'%y%m%d')" "$inventory" || fail 'batch code received date missing'
grep -Fq "supplier_id IS NULL THEN '000'" "$inventory" || fail 'supplierless batch code must use 000'
pass 'Batch identifiers include batch/product/supplier/date components'

# Existing invoice random suffixes may vary; checker validates format, not legacy CRC value.
grep -Fq "BINARY invoice_number NOT REGEXP BINARY CONCAT('^INV-'" "$helper" || fail 'migration checker must accept any valid three-digit invoice suffix'
grep -Fq "MOD(CRC32(CONCAT('MINIPOS-V6:'" "$helper" || fail 'legacy invoice backfill must be deterministic'
pass 'Database migration backfills legacy invoices deterministically and validates new random suffixes'

# Help center documents all formats.
grep -Fq 'BRG-YY-NNN' "$help" || fail 'product code format missing from help center'
grep -Fq 'SUP-YY-NNN' "$help" || fail 'supplier code format missing from help center'
grep -Fq 'INV-YYMMDD-NNNN-RRR' "$help" || fail 'invoice format missing from help center'
grep -Fq 'BATCH-NNNN-PPP-SSS-YYMMDD' "$help" || fail 'batch format missing from help center'
pass 'GUI help center documents all automatic code formats'
printf 'PASS: MINI POS code format v6 checks complete.\n'
