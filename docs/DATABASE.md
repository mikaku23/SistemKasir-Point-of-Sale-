# MINI POS Database v2

Database: `mini_pos`; engine: InnoDB; charset: utf8mb4. Target: MySQL 8.0.16+ or MariaDB 10.5+.

## Tables

| Table | Purpose |
|---|---|
| `users` | Single Admin application account |
| `products` | Product master, original selling price, aggregate stock and weighted-average HPP summary |
| `transactions` | Cash-sale header plus subtotal, discount, PPN and payment snapshots |
| `transaction_details` | Immutable product/price/promo/HPP snapshots per sale |
| `stock_movements` | Audit trail of IN, OUT, ADJUSTMENT, SALE and EXPIRED |
| `operating_expenses` | Non-voided/voided operating expenses; not purchase cost of inventory |
| `tax_settings` | Versioned PPN configuration; old rows remain for historical references |
| `product_promotions` | Product percentage promotions with start/end times and status |
| `inventory_batches` | Receipt batch, cost/unit, original and remaining quantity, expiry date |
| `stock_movement_batch_details` | Exact batch allocations and cost for stock movement audit |

## Inventory fields and formulas

- `products.stock`: aggregate available quantity/cache. It must equal the sum of remaining non-expired batches before mutation or checkout.
- `products.average_cost`: weighted-average HPP/unit summary of the remaining batches. `NULL` means unvalued, not Rp0.
- `inventory_batches.unit_cost`: acquisition cost per unit for that receipt batch.
- Batch receipt total = `quantity_received × unit_cost`.
- Current inventory value = `SUM(quantity_remaining × unit_cost)` for remaining batches.
- Average HPP/unit = inventory value / total remaining quantity (six decimals).
- FEFO order = dated batch with earliest expiry, then received timestamp, then ID; no-expiry batches are last.
- Expired means `expires_on < CURDATE()`. The expiry movement and batch allocations are audited as `EXPIRED`.

## Sales snapshots

`transactions.subtotal` is post-promo/pre-PPN revenue; `discount_total` stores promo reduction; `tax_percent_snapshot` and `tax_amount` preserve PPN; `total` is the amount payable including PPN. `transaction_details.original_unit_price`, `unit_price`, `promo_percent_snapshot`, `discount_subtotal`, `subtotal`, and cost fields preserve the line values at checkout. Historical rows are not recalculated from today's product/promo/tax settings.

## Migrations

Fresh database: import `database/schema.sql`; optional sample items: import `database/seed.sql` once.

Existing earlier v1 database: back up first, ensure the 20261202 costing/operating-expenses migration is applied, inspect `information_schema`, then run `database/migrations/20261217_add_batches_tax_promotions.sql` exactly once. Do not import fresh schema/seed over a populated database. See `docs/DATABASE_MIGRATION_V2.md` for commands and legacy stock valuation steps.

## Application privileges

Application DB user requires `SELECT`, `INSERT`, `UPDATE`, and `CREATE TEMPORARY TABLES` on `mini_pos.*`. Grant permissions to the exact host account returned by `SELECT CURRENT_USER()`; `mini_pos_app@localhost` and `mini_pos_app@127.0.0.1` are distinct. See `docs/DATABASE_PRIVILEGES_FIX.md`. Run schema/migrations using a database administrator, not the restricted application account. Do not use root for ordinary application access.

`lib/core/db.sh` relies on the default backslash SQL escaping mode; do not enable `NO_BACKSLASH_ESCAPES` for the application connection. `db_transaction` executes all DML statements in one connection and commits/rolls back as a unit. Avoid DDL inside those business transactions because DDL may cause implicit commits.


## v6.0 automatic identifiers

Kode tampilan Barang, Supplier, Invoice, dan Batch dibuat otomatis dari primary key dan tanggal terkait. Untuk database lama, gunakan `bin/upgrade-db-v6.sh --check` lalu `--apply` bila diperlukan. Helper membuat backup, mengisi `batch_code` dan `checkout_token` bila belum tersedia, memperbarui snapshot kode produk dan referensi invoice yang ditulis di audit movement, lalu memverifikasi constraint unik. Jangan reset database atau mengimpor ulang schema pada instalasi berisi data. Lihat `docs/CODE_FORMATS_V6.md` serta `docs/UBUNTU_UPGRADE_V6.md`.
