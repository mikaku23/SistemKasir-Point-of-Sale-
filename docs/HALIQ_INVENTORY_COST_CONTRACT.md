# Shared contract v2 — Inventory batches, HPP and FEFO

Haliq owns canonical schema/transaction integration; Rafis owns Inventory UI and API module implementation. This document describes the integrated v2 contract.

## Canonical fields and tables

- `products.stock`: aggregate quantity of live batches, used as a checked cache.
- `products.average_cost`: weighted-average HPP/unit of the remaining stock (six decimals); NULL means unvalued.
- `inventory_batches`: one row for each IN/opening batch with received/remaining quantity, unit cost, expiry, received date and actor.
- `stock_movement_batch_details`: exact batch allocation per IN/OUT/ADJUSTMENT/SALE/EXPIRED movement.
- `stock_movements`: positive movement quantity, direction through stock_before/stock_after, cost snapshot and audit notes.

## Rules

1. One IN creates one new batch. Batch cost = quantity received × unit cost.
2. Current stock value = SUM(remaining quantity × unit cost) over live batches. Displayed HPP/unit is that value divided by remaining quantity.
3. OUT, downward adjustment and SALE allocate by FEFO: earliest expiry first, then received time and batch ID; non-expiring batches last.
4. Each allocation is written to `stock_movement_batch_details`. Sales additionally store immutable transaction-detail HPP snapshots.
5. Expired means `expires_on < CURDATE()`. Remaining units are removed from stock and audited as EXPIRED. Do not silently lose expired batch value.
6. `products.stock` must equal the sum of batch balances before any stock mutation/checkout. Mismatches fail closed pending reconciliation.
7. Old aggregate stock may be given one opening batch through `inventory_opening_valuation`; it must not increase aggregate stock and must carry documented cost/expiry information.
8. Stock additions/changes and movements execute inside one `db_transaction`. All failures roll back together.
9. Inventory does not create SALE movements; checkout creates transaction, details, batch allocations and SALE movement atomically.
10. Inventory must never change the product's selling price, code or name.

Read `docs/RAFIS_INVENTORY.md`, `docs/FINANCIAL_RULES.md`, and `docs/DATABASE_MIGRATION_V2.md` for signatures, UI and migration procedure.
