# MINI MART v6.7.0 — GUI refinement

Basis: MINI MART v6.6.0. This release keeps the update limited to the Web GUI and its presentation logic. CLI and shared Bash business modules are unchanged.

## Supplier page

- The default tab is now Kelola Supplier; Daftar Batch remains available as the second tab.
- Batch filter controls live in a horizontally scrollable strip when the controls do not fit the panel width.
- Removed the dedicated Aksi/Detail Batch table column. Batch detail is opened by selecting the batch code in the index.

## Inventory forms

- Stock IN pre-fills Harga modal per unit from the current moving weighted-average HPP when available. If current on-hand HPP is absent but a previous batch exists, the latest historical batch unit cost is used as an explicitly labeled reference. The value remains editable for the new receipt.
- When neither HPP nor batch history exists, the modal input is left empty and a helper shows the product's original selling price as reference only; it is explicitly not treated as purchase cost.
- The inventory list response adds read-only `last_batch_unit_cost` and `has_batch_history` fields to support this GUI reference; it does not change inventory accounting or write behavior.
- Adjustment always displays the current average HPP, or the latest historical batch unit cost when no current on-hand average is available, in the modal field. When increasing stock, the value is editable and becomes the cost for the new batch. When decreasing or leaving stock unchanged, the field is informational/disabled; decreases continue to use each allocated batch's historical cost.
- Existing no-op behavior remains: unchanged target stock does not create an adjustment.

## Database and CLI

- No database schema or data migration.
- CLI, `cli/`, and `lib/modules/` are unchanged from v6.6.0.
