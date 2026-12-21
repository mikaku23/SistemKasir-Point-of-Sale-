# MINI MART v6.6.0 — GUI-only update

Basis: MINI POS v6.4.0 (`main`, commit `78f242d`).

## Scope

- Perubahan hanya pada Web GUI, API GET yang khusus mendukung layar direktori batch, metadata rilis, installer/deployer, dan tes GUI/API.
- Tidak mengubah `cli/` atau `lib/modules/`; alur CLI dan business logic bersama dipertahankan dari v6.4.
- Tidak ada perubahan schema atau migrasi database.

## GUI changes

- Rebrand visible Web GUI from MINI POS to MINI MART; cache-buster assets moved to `v=6.6.0`.
- Supplier page opens with a batch directory, filters for supplier, date range, status, and search, batch detail, receipt value, and separate supplier management tab.
- Supplier profile summary labels clearly identify totals for batches, received units, remaining units, and purchase value. Receipt history includes purchase value.
- Stock-in displays the product's list price, promo, and final selling price separately from the batch unit purchase cost.
- Stock adjustment pre-fills current stock and current average unit HPP; unchanged target is a no-op. Existing server-side adjustment rules remain authoritative.
- Financial report exposes non-sales inventory expense (manual OUT + expired + downward adjustment) and its individual breakdown, keeping gross profit and operating result mathematically consistent.
- GUI indexes use newest-first ordering for record-oriented lists; analytical charts/rankings retain semantic ordering.

## Batch directory API

Added authenticated GET actions `inventory.batches` and `inventory.batch_detail` for the GUI. They are read-only and return batch purchase/remaining values and movement details. Query parameters are validated before SQL is composed. These endpoints do not create or mutate inventory.

## Database

No schema change. Do not reset, re-import, seed, or rerun migrations for this release.
