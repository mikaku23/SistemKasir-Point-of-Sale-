# MINI POS v5.2.0 — Supplier detail query fix

## Fixed
- Fixed supplier detail retrieval on MariaDB. The recent-receipts derived table now filters using the already validated numeric supplier ID instead of referencing the outer query alias `s.id`.
- This repairs supplier creation readback, detail view, edit readback, and activate/deactivate readback, all of which use `supplier_detail`.
- Added a regression test to ensure the derived table does not refer to an outer query alias.

## Database
- No database migration is required.
- Existing supplier records and `inventory_batches.supplier_id` references are preserved.
- The supplier record that may have been inserted before the earlier detail-readback error is not duplicated or removed by this update.

## Upgrade
- Replace the project source with this package using `bin/install-ubuntu-source.sh`.
- Run `bash tests/smoke.sh`.
- Redeploy the Web GUI only if needed using `bash bin/deploy-web-ubuntu.sh /var/www/mini-pos`.
