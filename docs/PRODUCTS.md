# Products — Modul Manajemen Barang

Pemilik: Bahram
Business layer: `lib/modules/products.sh`
CLI: `cli/modules/products.sh`
API route: `lib/api/routes/products.sh`
Web: `web/pages/products.html`, `web/assets/js/modules/products.js`
Test: `tests/modules/products.sh` (isolated/mock) dan `tests/manual_products_crud.sh` (database lokal)

## Ruang lingkup

Products adalah master data barang. Modul ini menambah, menampilkan, mencari, mengubah data master, memfilter stok menipis, dan menonaktifkan barang. Products **bukan** modul pergerakan stok.

- Barang baru selalu memiliki `stock = 0`.
- `product_update` hanya mengubah `product_code`, `name`, `price`, dan `min_stock`.
- Stok masuk, keluar manual, dan penyesuaian dilakukan oleh Inventory (Rafis).
- Penjualan mengurangi stok dan mencatat `SALE` melalui transaksi atomik (Haliq).
- Nonaktifkan barang menggunakan `UPDATE products SET is_active=0`; data historis tetap dipertahankan.
- Barang nonaktif tidak boleh dijual. Validasi akhir ada pada business logic transaksi, bukan di halaman Products.

## Validasi master data

| Field | Aturan aplikasi |
|---|---|
| `product_code` | Wajib, bukan whitespace-only, maksimal 40 karakter, tanpa karakter kontrol, unik |
| `name` | Wajib, bukan whitespace-only, maksimal 120 karakter, tanpa karakter kontrol |
| `price` | Integer Rupiah, lebih besar dari nol, maksimal `9007199254740991` (`Number.MAX_SAFE_INTEGER`) agar nilai JSON tetap presisi di CLI/Web |
| `min_stock` | Integer nonnegatif, maksimal `INT UNSIGNED` |
| `stock` | Dibuat `0`; tidak dapat diubah dari modul Products |
| `is_active` | Produk baru `1`; penghapusan adalah soft delete menjadi `0` |

Database canonical tetap mengikuti `database/schema.sql` (`price` tetap bertipe `BIGINT UNSIGNED`). Modul Products tidak mengubah schema. Karena browser JavaScript dan parser JSON memakai angka yang presisi hingga `Number.MAX_SAFE_INTEGER`, aplikasi membatasi nilai harga pada batas tersebut untuk menjaga hasil Rupiah tetap eksak dan konsisten antara CLI dan Web. Schema juga mengizinkan `price=0`, tetapi validasi bisnis aplikasi mewajibkan harga lebih besar dari nol.

## Business function contract

```bash
product_create <product_code> <name> <price> <min_stock>
product_list [active|inactive|all] [search] [low_stock:0|1]
product_find --id <id>
product_find --search <term> [active|inactive|all]
product_update <id> <product_code> <name> <price> <min_stock>
product_delete <id>
```

Fungsi menggunakan `db_query` dan `db_escape` dari `lib/core/db.sh`; tidak membuat koneksi database sendiri. Sukses mengeluarkan JSON data di stdout. Diagnostik dikeluarkan ke stderr.

Return code: `0` sukses, `1` input/dependency tidak valid, `2` database error, `3` barang tidak ditemukan, `4` kode barang duplikat. Pemeriksaan unique index tetap menjadi pertahanan akhir; setelah INSERT/UPDATE gagal, fungsi memeriksa ulang kode agar benturan serentak dapat dipetakan ke return code `4`.

## API contract untuk Haliq

Semua route functions sudah tersedia dan menggunakan business functions yang sama. `cgi-bin/api.cgi` otomatis me-load file route non-empty. Dispatcher pusat tetap milik Haliq.

| Action | Method | Query/body |
|---|---|---|
| `products.list` | GET | `status` (active/inactive/all), `search`, `low_stock` (0/1) |
| `products.find` | GET | `id` **atau** `search` + optional `status`; tidak boleh keduanya |
| `products.create` | POST | `{product_code:string,name:string,price:integer,min_stock:integer}` |
| `products.update` | POST | `{id:integer,product_code:string,name:string,price:integer,min_stock:integer}` |
| `products.delete` | POST | `{id:integer}`; soft delete |

Sukses menggunakan `api_set_success(message, data)`; gagal menggunakan `api_set_error(status, message)`. Return code bisnis dipetakan: invalid `422`, DB `500`, not found `404`, duplicate code `409`. Route hanya parsing/validasi HTTP dan memanggil business functions; tidak menulis SQL bisnis ulang.

Semua action harus didaftarkan Haliq pada `lib/api/router.sh`. Session Admin wajib untuk seluruh action Products; semua POST wajib melewati CSRF validation di router sebelum route function dipanggil.

### Perubahan shared yang diperlukan oleh Haliq

1. Tambahkan dispatch `products.list` dan `products.find` untuk GET dengan `api_require_session`.
2. Tambahkan dispatch `products.create`, `products.update`, dan `products.delete` untuk POST dengan `api_require_session && api_require_csrf`.
3. Tambahkan status phrase `409) reason='Conflict'` pada `api_emit`.
4. Perluas `window.MINIPOS_API.apiRequest(action, options)` agar mendukung `options.query`, misalnya `{ query: { status, search, low_stock } }`, dan menserialisasi nilai tersebut ke query string bersama `action`. Implementasi lama belum mendukung query parameter tambahan sehingga filter Web belum dapat berjalan sampai perubahan shared ini diterapkan.
5. Setelah itu, lakukan uji runtime di Ubuntu + Apache CGI. Pemeriksaan Windows/Git Bash tidak membuktikan runtime CGI.

## Pengujian

Isolated tests (tidak membutuhkan database dan tidak memodifikasi data):

```bash
bash -n lib/modules/products.sh
bash -n cli/modules/products.sh
bash -n lib/api/routes/products.sh
bash -n tests/modules/products.sh
bash tests/modules/products.sh
node --check web/assets/js/modules/products.js
```

Database test (memerlukan config lokal dan MySQL/MariaDB aktif):

```bash
bash tests/manual_products_crud.sh
```

Jangan memasukkan `config/database.conf` ke Git atau arsip handoff. Modul ini tidak mengubah stok; verifikasi alur stok menjadi bagian integrasi Products + Inventory + Transactions.
