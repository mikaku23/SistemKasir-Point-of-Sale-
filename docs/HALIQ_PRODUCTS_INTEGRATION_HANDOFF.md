# Haliq Integration Handoff — Products (Bahram)

Status: central API dispatch and shared GET-query serialization are implemented in the Haliq branch. Apache CGI/database runtime verification remains pending in the Ubuntu integration environment.

## Files supplied by Bahram

- `lib/modules/products.sh` — shared Products business logic used by CLI/API.
- `cli/modules/products.sh` — Products terminal menu.
- `lib/api/routes/products.sh` — route functions `api_route_products_*`.
- `web/pages/products.html` — Products page.
- `web/assets/js/modules/products.js` — form, filters, table and actions.
- `tests/modules/products.sh` — isolated business/API route tests with DB mocks.
- `docs/PRODUCTS.md` — business and API contract.

## 1. Router registration completed in Haliq branch

The CGI entry point sources all non-empty files under `lib/api/routes/`. The central router now dispatches the five Products actions below and enforces session + CSRF before calling them.

| Action | HTTP | Required router guard | Function |
|---|---|---|---|
| `products.list` | GET | `api_require_session` | `api_route_products_list` |
| `products.find` | GET | `api_require_session` | `api_route_products_find` |
| `products.create` | POST | `api_require_session && api_require_csrf` | `api_route_products_create` |
| `products.update` | POST | `api_require_session && api_require_csrf` | `api_route_products_update` |
| `products.delete` | POST | `api_require_session && api_require_csrf` | `api_route_products_delete` |

The implemented case arms follow this contract (reference only; do not duplicate them in the module route file):

```bash
products.list)
    if [[ "$API_METHOD" != 'GET' ]]; then
        api_set_error 405 'products.list harus GET.'
    elif api_require_session; then
        api_route_products_list
    fi ;;
products.find)
    if [[ "$API_METHOD" != 'GET' ]]; then
        api_set_error 405 'products.find harus GET.'
    elif api_require_session; then
        api_route_products_find
    fi ;;
products.create)
    if [[ "$API_METHOD" != 'POST' ]]; then
        api_set_error 405 'products.create harus POST.'
    elif api_require_session && api_require_csrf; then
        api_route_products_create
    fi ;;
products.update)
    if [[ "$API_METHOD" != 'POST' ]]; then
        api_set_error 405 'products.update harus POST.'
    elif api_require_session && api_require_csrf; then
        api_route_products_update
    fi ;;
products.delete)
    if [[ "$API_METHOD" != 'POST' ]]; then
        api_set_error 405 'products.delete harus POST.'
    elif api_require_session && api_require_csrf; then
        api_route_products_delete
    fi ;;
```

These arms deliberately do not call `api_emit` or `return` from `api_main`; they set the response or call the route, then let the router's existing single final `api_emit` run after the `case`.

The shared `api_emit` status reason mapping also includes HTTP 409 (`Conflict`).

```bash
409) reason='Conflict' ;;
```

## 2. Shared API GET-query serialization completed in Haliq branch

Current `window.MINIPOS_API.apiRequest(action, options)` builds only `?action=...`. It does not serialize `options.query`, while the Products page calls:

```javascript
api.apiRequest('products.list', {
  query: { status, search, low_stock }
});
```

The shared API client now serializes `options.query` using `URLSearchParams` and retains POST/CSRF behavior:

```javascript
const params = new URLSearchParams({ action });
for (const [key, value] of Object.entries(options.query || {})) {
  if (value !== undefined && value !== null) params.set(key, String(value));
}
const response = await fetch(`/cgi-bin/api.cgi?${params.toString()}`, init);
```

Preserve existing credentials, headers, CSRF header injection, response parsing, and error handling. This change is shared and belongs to Haliq.

## 3. API contract and expected responses

### GET list

```text
/cgi-bin/api.cgi?action=products.list&status=active&search=kopi&low_stock=1
```

`status`: `active`, `inactive`, or `all`. `search`: optional substring against product code/name. `low_stock`: `0` or `1`.

Success data is a JSON array. An empty result is `[]`, not `null`.

### GET find

```text
/cgi-bin/api.cgi?action=products.find&id=12
/cgi-bin/api.cgi?action=products.find&search=kopi&status=all
```

Use `id` or `search`, not both. ID lookup returns one object; search returns an array.

### POST create

```json
{
  "product_code": "BRG010",
  "name": "Kopi Susu 250ml",
  "price": 8500,
  "min_stock": 4
}
```

The server creates the row with `stock=0` and `is_active=1`. The browser must not submit stock as an editable field.

### POST update

```json
{
  "id": 12,
  "product_code": "BRG010",
  "name": "Kopi Susu 250ml",
  "price": 9000,
  "min_stock": 5
}
```

Update may change code, name, selling price, and minimum stock. It cannot change stock or active status.

### POST soft delete

```json
{ "id": 12 }
```

This sets `is_active=0`; it must not physically delete the row or associated historical references.

Response envelope:

```json
{
  "ok": true,
  "message": "Barang berhasil ditambahkan.",
  "data": {}
}
```

Expected failure statuses: `401` no session, `403` invalid CSRF, `404` product ID absent, `409` duplicate product code, `422` invalid request/business input, `500` database failure.

## 4. Ubuntu + Apache CGI verification

Run these checks in the actual Ubuntu integration environment; do not infer a runtime pass from Git Bash or `node --check`.

```bash
bash -n lib/modules/products.sh
bash -n cli/modules/products.sh
bash -n lib/api/routes/products.sh
bash tests/modules/products.sh
bash tests/smoke.sh
node --check web/assets/js/modules/products.js
sudo apachectl configtest
```

Confirm Apache CGI is enabled, `cgi-bin/api.cgi` is executable, the configured virtual host exposes only the intended Web document root, and internal directories (`lib`, `config`, `database`, `storage`, `.git`) are not web-accessible. Never copy `config/database.conf` into the handoff ZIP.

After logging in through the browser, verify:

1. `auth.me` succeeds and Products loads without a redirect.
2. Active/inactive/all filters, substring search, and low-stock filter change the server response correctly.
3. Create a test product; the response and database row both show `stock=0`.
4. Edit price/name/min_stock; verify `stock` stays unchanged.
5. Attempt a duplicate `product_code`; expect HTTP `409`.
6. Deactivate the test product; it disappears from Active and remains visible in Inactive/All with `is_active=0`.
7. Verify a nonactive product cannot be sold (transaction behavior is Haliq's scope).
8. Retry a POST without CSRF; expect `403`. Retry without session; expect `401`.

Useful diagnostics:

```bash
sudo tail -n 100 /var/log/apache2/error.log
sudo journalctl -u apache2 -n 100 --no-pager
```

For local `curl` tests, use only a temporary test session cookie and CSRF token from that login session. Do not put real session IDs, passwords, database passwords, or tokens in this document or in Git.

## 5. Items that must remain outside Bahram's scope

- `lib/api/router.sh`: central dispatcher and auth/CSRF orchestration.
- `web/assets/js/api.js`: shared GET query serialization and CSRF client.
- `web/assets/css/style.css`: global stylesheet.
- `database/schema.sql`: canonical schema.
- Inventory stock movements and costing: Rafis, coordinated with Haliq.

Products route dispatch and query serialization are now integrated at code level. Products is still not verified end-to-end through Apache CGI and the configured database.
