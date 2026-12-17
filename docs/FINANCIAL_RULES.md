# MINI POS — Financial, Promotion and Inventory Rules (v2)

## 1. Selling price, promo and PPN

- `products.price` selalu menyimpan **harga asli/master**. Promo tidak pernah menimpa harga ini.
- Promo dibuat per produk dengan `discount_percent`, `starts_at`, `ends_at`, dan `is_active`. Hanya promo yang aktif dan berada dalam jendela waktu `starts_at <= NOW() AND ends_at > NOW()` yang memengaruhi harga.
- Harga diskon per unit = `ROUND(harga_asli × persentase_diskon / 100, 0)`.
- Harga akhir per unit = harga asli − diskon per unit.
- Subtotal item = harga akhir × kuantitas; subtotal transaksi = jumlah subtotal semua item.
- PPN dihitung setelah promo: `PPN = ROUND(subtotal × tarif_PPN / 100, 0)`.
- Total pembayaran = subtotal setelah promo + PPN.
- PPN adalah kewajiban/pungutan yang dipisahkan dari omzet toko. Omzet laporan memakai subtotal bersih setelah promo dan sebelum PPN.
- Setiap transaksi menyimpan snapshot harga asli, harga akhir, promo/persentase, diskon, tarif PPN, nominal PPN dan total. Mengubah promo/PPN ke depan tidak mengubah transaksi lampau.

## 2. Batch costing and FEFO

Each receipt is a distinct row in `inventory_batches`:

- `quantity_received`: quantity received in this batch.
- `quantity_remaining`: balance still physically available from this batch.
- `unit_cost`: acquisition cost per unit for this batch.
- `expires_on`: last valid date, `NULL` means non-perishable/no expiry tracking.
- `received_at`: receipt timestamp; tie-breaker when expiry dates match.

Formulas:

- Batch acquisition cost = `quantity_received × unit_cost`.
- Current stock quantity = sum of `quantity_remaining` across active, non-expired batches.
- Current stock value = sum of `quantity_remaining × unit_cost` across those batches.
- Displayed weighted-average HPP/unit = current stock value / current stock quantity (6 decimals); it is a summary, not a replacement for the individual batch cost.
- The CLI inventory table's “NILAI STOK” means the value of stock still on hand, not lifetime total purchases. Historical receipt cost is available in the IN movement/batch details.

Every OUT, downward ADJUSTMENT and SALE allocates units with FEFO:

1. Earliest `expires_on` first.
2. For equal expiration dates, earliest `received_at` then lowest batch ID.
3. Batches with no expiration date are consumed after dated batches.

Exact batch allocation and cost are written to `stock_movement_batch_details`. Sale line and stock movement also hold immutable cost snapshots for reports. A change in future purchasing costs cannot rewrite old COGS.

## 3. Opening valuation after upgrading an old database

A v1 database can have `products.stock > 0` but no batch rows. The application must not assume that the latest purchase price is the cost of all old units. Use the CLI's **Valuasi saldo stok lama** once per affected product:

- Record a defensible cost/unit.
- Choose expiry days or `0` if non-perishable/unknown and policy allows no expiry tracking.
- Record the source/reason in notes.
- The operation creates one opening batch equal to existing stock. It does **not** increase `products.stock`.

If current aggregate stock differs from the sum of batches, normal stock mutations and checkout fail closed until reconciliation. Do not fix by manually changing aggregate quantities without matching batch history.

## 4. Expiration

A batch is considered expired when `expires_on < CURDATE()`, i.e. after its printed/entered expiry date has ended. The remaining units are removed from aggregate stock, set to zero remaining in the batch, and audited as an `EXPIRED` movement with batch detail. Expired stock loss uses the batch acquisition value, not selling price.

The application sweeps expired batches on CLI start, authenticated API requests and before stock mutations/checkout. `bin/expire-stock.sh` can be scheduled daily on Ubuntu to process expiration even if no user opens the application. Actual wall-clock automation requires that scheduled script/cron; when the server is stopped no program can execute a background sweep.

## 5. Financial report

- Sales revenue = `SUM(transactions.subtotal)` (after promo, before PPN).
- Promo discount = `SUM(transactions.discount_total)`.
- PPN collected = `SUM(transactions.tax_amount)`, split by `tax_percent_snapshot`.
- Customer payment total = `SUM(transactions.total)` (subtotal + PPN).
- HPP/COGS = sum of immutable transaction detail cost snapshots.
- Gross profit = sales revenue − HPP.
- Operating expenses = non-voided rows in `operating_expenses` for the selected date range.
- Non-sale inventory usage/loss = cost of manual OUT, expired stock, and downward ADJUSTMENT. SALE must not be subtracted a second time because it is already in HPP.
- Operating result based on recorded costs = gross profit − operating expenses − non-sale inventory usage/loss.

If any transaction HPP or inventory reduction cost in the selected period is unknown, the matching costing completion flag is false and the result is null/unavailable. Never interpret unknown cost as zero. This report is not a complete audited accounting statement; it excludes unrecorded costs, returns/refunds, depreciation, financing and other ledger categories that are outside the current scope.
