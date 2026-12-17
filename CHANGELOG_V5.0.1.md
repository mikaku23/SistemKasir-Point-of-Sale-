# MINI POS 5.0.1 — Supplier migration verification fix

- Fixed `upgrade-db-v5.sh` supplier index verification.
- MariaDB `information_schema.statistics` returns one row per indexed column; the composite `(supplier_id, received_at)` index therefore returns two rows.
- The helper now counts distinct index names, so a correctly-created composite index is recognized as one index.
- No schema or application business-logic changes. Existing v5.0 databases with the supplier table, column, index, and foreign key already applied will pass `--check` without rerunning the migration.
