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
- `inventory_add`, `inventory_issue`, `inventory_adjust`, `inventory_list`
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
