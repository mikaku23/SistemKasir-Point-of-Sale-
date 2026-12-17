# Haliq — Transactions, PPN, Promotions and Finance (v2)

## Integration contract

- One Admin account and session/CSRF protected API.
- Browser submits product IDs, quantities and tendered cash only. Prices, promotions, PPN, stock, HPP and total are recalculated by Bash/MySQL.
- `products.price` remains the original selling price. A promotion is an effective-time-window row in `product_promotions`; final price is derived, never written over the master price.
- PPN settings are versioned in `tax_settings`. Existing transactions preserve tax percent and amount snapshots.
- `subtotal` is the post-promotion/pre-PPN sale amount. `discount_total` records promo discounts. `tax_amount` is computed from that subtotal. `total = subtotal + tax_amount`.
- Checkout sweeps expired batches, validates product/batch balance, locks stock rows, allocates FEFO batches, writes transaction header/details, batch detail allocations and SALE movements in a single `db_transaction`.
- Transaction detail snapshots include original and final unit prices, promo percent/discount, quantity, subtotal and cost. History/report never reprice historical transactions from current product/tax/promo settings.

## Reporting contract

- Sales revenue: `SUM(transactions.subtotal)` (after promo, before tax).
- Promo discount and PPN are separate columns; PPN is not store revenue.
- Customer payment total: `SUM(transactions.total)`.
- COGS/HPP uses immutable line snapshots.
- Gross profit = sales revenue − COGS.
- Non-sale inventory losses include OUT, EXPIRED and downward ADJUSTMENT. SALE is already in COGS and is not subtracted again.
- A missing historical cost remains NULL/incomplete, never silently zero.

## API routes

`transactions.calculate`, `transactions.create`, `tax.current`, `tax.set`, `tax.delete`, `promos.list`, `promos.create`, `promos.update`, `promos.delete`, `history.list`, `history.detail`, `reports.daily`, `reports.summary` and dashboard endpoints are dispatched through `/cgi-bin/api.cgi`. GET routes require Admin session; mutations require Admin session + CSRF.

## Database setup and testing

Fresh database: `database/schema.sql`. Existing v1 database: backup, ensure the old costing/operating-expenses migration is in place, then apply `database/migrations/20261217_add_batches_tax_promotions.sql` exactly once. See `docs/DATABASE_MIGRATION_V2.md`.

Mock/unit tests: `bash tests/smoke.sh`. This does not replace runtime MySQL/MariaDB + Apache testing. Before production, test promo expiry, tax changes between transactions, insufficient stock rollback, FEFO across multiple batches, expired stock sweep, history detail and report tax/promo breakdowns.
