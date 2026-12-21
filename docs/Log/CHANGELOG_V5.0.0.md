# MINI POS v5.0.0

- Added supplier master data for CLI and Web GUI.
- Added supplier CRUD with soft-delete/reactivation and receipt-history detail.
- Required an active supplier for stock-in (IN).
- Linked each received batch to its supplier and exposed supplier identity in stock movement history.
- Added additive, backup-first, partial-state-aware database upgrade helper.
- Preserved FEFO, HPP, inventory valuation, transactions, CLI and shared Bash business logic.
