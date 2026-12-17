# MINI POS Architecture

## One application, two interfaces, one Bash business layer

```text
CLI (Bash) -------------------------------+
                                          |
Web Browser -> Apache CGI -> API routes --+--> lib/modules/*.sh --> lib/core/db.sh --> MySQL/MariaDB
```

- CLI menus call business functions directly.
- Web API routes validate/translate HTTP input and call the same business functions.
- Business modules must not duplicate connection code. Use `db_query`, `db_escape`, and `db_transaction`.
- JavaScript handles rendering and form interaction only.
- `config/database.conf` is local and must not be committed.

## Directory ownership

- `bin/`, `lib/core/`, `lib/bootstrap.sh`, `cgi-bin/`, shared API/router and shared Web shell: Haliq.
- `lib/modules/products.sh`, `cli/modules/products.sh`, Products API/page: Bahram.
- Inventory equivalents: Rafis.
- Supplier master (`lib/modules/suppliers.sh`, CLI, API, and Web page): shared Bash business module used by Inventory and Web GUI.
- Transactions: Haliq.
- History equivalents: Hasan.
- Reports equivalents: Haikal.

## Shared function contract

- `db_query SQL`
- `db_escape VALUE`
- `db_transaction SQL_BODY`
- `db_ping`

Modules should expose stable functions:
- `product_create`, `product_list`, `product_find`, `product_update`, `product_delete`
- `supplier_list`, `supplier_detail`, `supplier_create`, `supplier_update`, `supplier_set_active`
- `inventory_add USER_ID PRODUCT_ID QTY UNIT_COST EXPIRY_DAYS NOTES IN|ADJUSTMENT SUPPLIER_ID`, `inventory_issue`, `inventory_adjust`, `inventory_list`
- `transaction_calculate_total`, `transaction_create`, `transaction_get_detail`
- `history_list`, `history_detail`
- `report_daily`, `reports_summary`
- `dashboard_summary`

Business functions print data (normally JSON) to stdout and send diagnostics to stderr. CLI and API format the result; business modules do not print menus or HTTP headers.


## Deployment permissions

`cgi-bin/api.cgi` must have executable mode on Linux and Apache must have `ExecCGI` enabled. The Apache worker account
needs read/traverse access to source and `config/database.conf`, but write access only to `storage/sessions`. Do not make
the application root, source, or database configuration writable by `www-data`. See `README.md` for the concrete Ubuntu
permission and virtual-host commands.


## Read-only APIs for completed modules

- `GET history.list` accepts optional `date_from`, `date_to`, `invoice_search`, and `limit`; with no filters it returns the latest records.
- `GET history.detail&id=<transaction_id>` delegates to `transaction_get_detail()` and uses immutable snapshots from `transaction_details`.
- `GET reports.daily&date=YYYY-MM-DD` (date optional) is the canonical team contract and calls `report_daily()`.
- `GET reports.summary&date_from=YYYY-MM-DD&date_to=YYYY-MM-DD` is a period-summary extension for the Web reports screen.

All History/Reports routes are session-protected and read-only. The period report separates sale HPP from non-sale stock reductions, excludes voided expenses, and marks financial results incomplete when cost snapshots are missing.


## Inventory API integration

- `GET inventory.list` and `GET inventory.history` require an authenticated session.
- `POST inventory.add`, `POST inventory.issue`, and `POST inventory.adjust` require an authenticated session plus a matching CSRF token.
- These actions are dispatched centrally in `lib/api/router.sh` and implemented by `lib/api/routes/inventory.sh`.


## Supplier and purchase traceability (v5.0)

- The Supplier page is part of the shared authenticated navigation between Products and Inventory.
- Supplier CRUD is implemented once in `lib/modules/suppliers.sh`; CLI and API call the same functions.
- New stock-in (`IN`) requires an active `supplier_id`. The ID is saved on the received `inventory_batches` row, and movement history resolves supplier provenance through `stock_movement_batch_details`.
- Supplier deactivation is a soft-delete (`is_active=0`); historical batches keep their supplier reference. A supplier referenced by past batches must not be physically deleted.
- Existing batches created before v5.0 retain `supplier_id=NULL`. Historical suppliers are not guessed or reconstructed.
- `bin/upgrade-db-v5.sh --apply` creates a backup before adding the Supplier table, nullable batch column, index, and foreign key. Use this helper instead of manually replaying the non-idempotent reference SQL migration.


## v6.0 automatic code generation

Bash business modules generate immutable display codes after obtaining database IDs: `BRG-YY-NNN`, `SUP-YY-NNN`, `INV-YYMMDD-NNNN-RRR`, and `BATCH-NNNN-PPP-SSS-YYMMDD`. The browser never chooses these codes. The migration helper `bin/upgrade-db-v6.sh` backs up and incrementally backfills existing records without dropping data. See `docs/CODE_FORMATS_V6.md`.
