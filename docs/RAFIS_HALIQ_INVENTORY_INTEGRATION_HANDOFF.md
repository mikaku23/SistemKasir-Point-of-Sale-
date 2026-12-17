# Handoff Rafis → Haliq: integrasi Inventory bersama

Rafis telah mengimplementasikan modul Inventory pada file miliknya. File bersama tidak diubah.

## 1. Route yang perlu didaftarkan Haliq

`cgi-bin/api.cgi` otomatis me-load file `lib/api/routes/inventory.sh`, tetapi `lib/api/router.sh` belum memiliki action Inventory. Tambahkan dispatch berikut pada switch `api_main`:

| Action | Method | Guard | Route |
|---|---|---|---|
| `inventory.list` | GET | `api_require_session` | `api_route_inventory_list` |
| `inventory.history` | GET | `api_require_session` | `api_route_inventory_history` |
| `inventory.add` | POST | session + CSRF | `api_route_inventory_add` |
| `inventory.issue` | POST | session + CSRF | `api_route_inventory_issue` |
| `inventory.adjust` | POST | session + CSRF | `api_route_inventory_adjust` |

Setiap route mengubah `API_STATUS`/`API_BODY` melalui `api_set_success` / `api_set_error`; jangan memanggil `api_emit` dari route. Router tetap melakukan satu emission.

## 2. CLI launcher/menu

`cli/modules/inventory.sh` telah menyediakan `cli_inventory_menu`. File `bin/pos.sh` belum me-load modul tersebut dan `cli/menu.sh` masih mempunyai placeholder menu [2]. Karena keduanya file Haliq, lakukan integrasi:

```bash
source "$ROOT/cli/modules/inventory.sh"
```

Pada pilihan `[2]` di `cli_main_menu`, panggil `cli_inventory_menu` bila fungsi tersedia.

## 3. API contract penting

`inventory.add` wajib menerima `unit_cost` integer Rupiah positif selain `product_id` dan `quantity`; field ini diperlukan untuk moving weighted-average. `inventory.adjust` menerima `new_stock` (stok akhir), bukan delta, dan `notes` wajib. `inventory.history` adalah tambahan read-only untuk menampilkan audit movement.

Actor `user_id` tidak diterima dari browser. Route meneruskan `${SESSION_USER_ID}` dari session Admin. CLI meneruskan `${CLI_USER_ID}` dari hasil login.

## 4. Smoke test bersama

Tambahkan ke `tests/smoke.sh`:

```bash
bash tests/modules/inventory.sh
node --check web/assets/js/modules/inventory.js
node tests/js/inventory-ui.test.cjs
```

Route API perlu diikutkan pada integration/router tests setelah dispatch terpasang. Jalankan `bash tests/smoke.sh`, `git diff --check`, lalu deploy/tes Apache CGI di Ubuntu.

## 5. Acceptance / runtime tests pada Ubuntu

- GET `inventory.list` dan `inventory.history` memerlukan session; POST tanpa session atau CSRF harus ditolak.
- IN barang bersaldo nol menginisialisasi `average_cost` dengan unit cost receipt.
- IN kedua menggunakan moving weighted average dan mencatat satu `IN` movement dengan `cost_total`.
- IN terhadap stock positif yang `average_cost IS NULL` ditolak sampai ada opening-stock valuation resmi.
- OUT mengurangi stok, snapshot biaya, tidak mengubah average cost, dan menolak underflow.
- Adjustment naik/turun memakai target akhir; nilai quantity di movement adalah delta positif. Stok awal harus sama dengan state yang dikunci agar adjustment bersamaan tidak menimpa perubahan lain.
- Adjustment dengan target sama tidak membuat movement quantity nol.
- Simulasikan SQL error setelah perubahan product; pastikan stock, average cost, dan movement rollback bersama.
- Tidak ada route Inventory yang dapat menulis movement `SALE`.
- Buka `/pages/inventory.html`; uji pencarian, filter stok menipis, modal IN/OUT/ADJUSTMENT, konfirmasi, pesan error/sukses, dan audit history termasuk SALE yang dibuat oleh Transactions.

## 6. File yang dimiliki Rafis

```text
lib/modules/inventory.sh
cli/modules/inventory.sh
lib/api/routes/inventory.sh
web/pages/inventory.html
web/assets/js/modules/inventory.js
tests/modules/inventory.sh
docs/RAFIS_INVENTORY.md
docs/RAFIS_HALIQ_INVENTORY_INTEGRATION_HANDOFF.md
tests/js/inventory-ui.test.cjs
```

Jangan mengedit schema, database adapter, router, shared API client, CSS global, CLI launcher/menu, atau smoke runner dari branch Rafis tanpa review dan koordinasi.
