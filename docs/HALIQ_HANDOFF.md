# Haliq — Core / Auth / Transactions / Dashboard Handoff

## Scope completed at code level

- Core bootstrap, safe configuration parsing under `set -u`, common validation/response helpers, and MySQL/MariaDB adapter.
- Database client discovery, option-file credentials, Git Bash path conversion, single-connection transaction batch, DB ping, and SQL escape contract.
- Single-Admin setup, SHA-512 crypt password hashing, username/password validation, login verification, random server-side session, expiry, CSRF token, logout, and protected API dispatch.
- Products actions integrated into central API router; shared API client serializes GET query values and retrieves CSRF token before a protected POST if required.
- Transactions CLI and Web cashier use the same Bash business logic. Server-side quote calculation checks active status, price, stock, known HPP and supported money range. Final sale rechecks data while updating locked product rows, then writes transaction header, immutable sale detail snapshots, stock decrement, and `SALE` movement in one DB transaction.
- Dashboard has separate completeness checks for sales HPP and non-sale inventory reductions. HPP/gross profit can remain visible if sales HPP is complete even if an unrelated stock reduction lacks cost; operating result remains NULL until both are complete.
- Canonical schema includes current average cost, sale and stock-movement cost snapshots, and operating expense records with void audit fields.
- Existing-schema migration, financial rules, weighted-average costing contract for Rafis, Haikal expense extension, and Ubuntu Apache permissions are documented.

## Verification performed in the audit environment

- `bash tests/smoke.sh`: PASS, including core/auth/session, Products, transactions, dashboard contract, API guards, API transaction validation, direct CGI smoke, API client test, and executable-bit checks.
- All JavaScript/CJS files: `node --check` PASS.
- `git diff --check`: PASS.
- `apachectl -t`: system Apache configuration parses successfully.
- `apachectl -t -C "Include $PWD/deploy/apache/mini-pos.conf.example"`: project virtual-host syntax parses successfully. The expected warning that `/var/www/mini-pos/web` does not yet exist is a deployment-path warning, not a syntax error.
- Direct CGI execution returns `401 Unauthorized` for `auth.me` without a session, proving the entry script loads and dispatches the router in this environment.

These are static, mock, and direct-process tests. They do NOT establish a live MySQL/MariaDB transaction or a request handled by the Apache service.

## Runtime limitations and dependencies

The audit container does not have `mysql` or `mariadb` client installed and has no configured database. Therefore the following remain unverified:

- Fresh schema creation and the one-time migration against a real engine.
- Admin setup/login/session/CSRF against a real database.
- Successful and failed `db_transaction` behavior with actual InnoDB rollback.
- Actual Apache-served browser requests and Apache worker permissions.
- Concurrent sale attempts, row locking and non-negative stock on a live InnoDB instance.

The current schema/runtime target is **MySQL 8.0.16+ or MariaDB 10.5+**. The MariaDB floor is 10.5 because the code uses `JSON_ARRAYAGG`; the `CHECK` constraints also need an engine version that enforces them. The Haliq runtime test needs a product with positive stock and a known `average_cost`. Until Rafis' Inventory IN flow is completed, a development-only test fixture or the completed Inventory module is required to value stock; never bypass valuation in normal application operation.

## Required handoff checks on Ubuntu

1. Confirm database server version and take a backup before applying migration.
2. For a fresh database, import `database/schema.sql`. For an older database, run `database/migrations/20261202_add_costing_and_operating_expenses.sql` exactly once after backup. Do not apply both paths to the same schema.
3. Configure a restricted `mini_pos_app` user with `SELECT`, `INSERT`, `UPDATE`, and `CREATE TEMPORARY TABLES`. Keep `config/database.conf` local and out of Git/ZIP.
4. Apply the ownership/permissions and Apache `cgid` virtual host in `README.md`; run `apachectl configtest`.
5. Run `bash tests/smoke.sh`, `source lib/bootstrap.sh && db_ping`, then setup the first Admin.
6. Verify login, `auth.me`, logout, expiry, CSRF denial, Products GET query filters, product creation/edit/deactivation.
7. With a valid stock valuation, verify `transactions.calculate`, a successful sale, detail HPP snapshots, stock decrement, and one matching `SALE` movement.
8. Verify insufficient stock, missing/inactive product, unknown HPP and insufficient payment do not create a sale. Verify DB failure/race rollback and no negative stock.
9. Verify dashboard sales HPP/gross profit independently from non-sale inventory movement costing, and operating result remains unavailable when any required cost snapshot is missing.
10. Inspect Apache error log and browser Network/Console; do not publish session IDs, passwords, or database credentials.

## Shared API actions now available

| Action | Method | Guard |
|---|---|---|
| `auth.login` | POST | Public login endpoint |
| `auth.me` | GET | Admin session |
| `auth.logout` | POST | Admin session + CSRF |
| `dashboard.summary` | GET | Admin session |
| `products.list`, `products.find` | GET | Admin session |
| `products.create`, `products.update`, `products.delete` | POST | Admin session + CSRF |
| `transactions.calculate` | POST | Admin session + CSRF |
| `transactions.create` | POST | Admin session + CSRF |

The router currently dispatches only the modules above. Rafis, Hasan and Haikal route actions are still owned by their respective members.

## Status

**Haliq implementation: complete at code level; runtime integration: pending Ubuntu + live database verification.** Do not describe the project as end-to-end error-free until the checks above pass.
