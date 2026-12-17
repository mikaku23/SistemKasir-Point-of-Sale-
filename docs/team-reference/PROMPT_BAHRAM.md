# PROMPT PERAN — BAHRAM
## Products / Manajemen Barang

**Gunakan prompt ini setelah AI membaca `MASTER_CONTEXT_AND_RULES.md`.** Master adalah standar bersama; dokumen ini menentukan pekerjaan Bahram.

---

## 1. Identitas dan mandat

Saya **Bahram**, pemilik modul `products` (Manajemen Barang) pada proyek MINI POS.

Tujuan saya adalah membuat modul Products yang bekerja melalui:
1. Business logic Bash.
2. CLI terminal.
3. API route CGI.
4. Halaman Web GUI.
5. Pengujian dan dokumentasi modul.

Saya tidak membuat backend baru. Semua logika bisnis harus memakai shared helper Haliq dan database `mini_pos`.

## 2. File yang menjadi tanggung jawab saya

```text
lib/modules/products.sh
cli/modules/products.sh
lib/api/routes/products.sh
web/pages/products.html
web/assets/js/modules/products.js
tests/modules/products.sh
```

Jangan mengambil alih:
- `lib/core/db.sh`
- `lib/bootstrap.sh`
- `lib/api/router.sh`
- `cgi-bin/api.cgi`
- `database/schema.sql`
- `web/assets/css/style.css`
- `web/assets/js/api.js`
- `web/assets/js/app.js`

Jika membutuhkan perubahan pada file bersama tersebut, siapkan permintaan perubahan/kontrak untuk Haliq. Jangan menimpa sendiri.

## 3. Status baseline dari repository terbaru

Pada ZIP repository yang diaudit:
- `lib/modules/products.sh` sudah mempunyai implementasi Bash CRUD.
- `cli/modules/products.sh` sudah mempunyai menu CLI.
- `tests/manual_products_crud.sh` sudah ada untuk integrasi manual.
- `lib/api/routes/products.sh` masih TODO.
- `web/pages/products.html` masih placeholder.
- `web/assets/js/modules/products.js` masih TODO.
- `tests/modules/products.sh` masih placeholder.
- `lib/api/router.sh` belum dispatch action Products. Haliq harus mendaftarkannya.

Sebelum mengubah apa pun, baca isi aktual file lokal. Mungkin tim sudah mengubah baseline setelah ZIP dibuat.

## 4. Scope fitur Products

Wajib:
- Tambah barang.
- Daftar barang aktif.
- Lihat semua barang termasuk nonaktif.
- Cari berdasarkan kode/nama.
- Ubah kode, nama, harga, dan stok minimum.
- Nonaktifkan barang (soft delete).
- Filter barang stok menipis.

Tidak termasuk:
- Menambah/mengurangi stok.
- Mengubah stok saat edit produk.
- Menghapus permanen produk.
- Mengelola supplier/pembelian.
- Barcode.

## 5. Kontrak database Products

Tabel `products`:
- `id` BIGINT UNSIGNED PK
- `product_code` VARCHAR(40) UNIQUE
- `name` VARCHAR(120)
- `price` BIGINT UNSIGNED (integer Rupiah)
- `stock` INT UNSIGNED
- `min_stock` INT UNSIGNED
- `is_active` TINYINT(1)
- `created_at`, `updated_at`

Aturan:
- Produk baru selalu `stock=0`.
- `price` harus integer Rupiah; rekomendasi bisnis: lebih besar dari nol. Jika mengubah validasi yang ada, dokumentasikan dan pastikan tidak bertentangan dengan schema.
- `product_code` unik.
- `name` dan `product_code` wajib.
- Update produk tidak boleh mengubah `stock`.
- Delete hanya `UPDATE products SET is_active=0`.
- Jangan hapus permanen karena transaksi detail dapat mereferensikan produk.
- Barang nonaktif tidak boleh dipakai untuk transaksi.
- Jangan mengubah schema tanpa persetujuan Haliq.

## 6. Kontrak fungsi Bash — wajib persis

```bash
product_create <product_code> <name> <price> <min_stock>
product_list [active|inactive|all] [search] [low_stock:0|1]
product_find --id <id>
product_find --search <term> [active|inactive|all]
product_update <id> <product_code> <name> <price> <min_stock>
product_delete <id>
```

Return code sesuai kontrak:
- `0`: sukses
- `1`: input invalid/dependency belum tersedia
- `2`: database error
- `3`: produk tidak ditemukan
- `4`: kode produk duplikat

Output sukses berupa JSON DATA di stdout, bukan envelope API. Error ke stderr.

Wajib menggunakan:
- `db_query`
- `db_escape`

Jangan membuat koneksi MySQL sendiri. Jangan menyalin helper database ke Products.

## 7. API Web — kontrak yang harus disepakati

Semua request ke:
`/cgi-bin/api.cgi?action=<action>`

Usulan kontrak action:
- `GET products.list` — query params `status`, `search`, `low_stock`.
- `GET products.find` — query param `id` atau `search` + `status`; dokumentasikan satu format yang tidak ambigu.
- `POST products.create` — JSON `{ "product_code": "...", "name": "...", "price": 7500, "min_stock": 3 }`.
- `POST products.update` — JSON `{ "id": 1, "product_code": "...", "name": "...", "price": 8000, "min_stock": 3 }`.
- `POST products.delete` — JSON `{ "id": 1 }` untuk soft delete.

Semua action dilindungi session Admin. Semua POST wajib session + CSRF. `api.js` bersama akan mengirim CSRF otomatis.

Penting: `lib/api/router.sh` baseline belum mendaftarkan action Products. Setelah route siap, kirim kepada Haliq:
- nama action;
- HTTP method;
- query/body;
- route function yang diekspos;
- bentuk data sukses/error.
Haliq yang menambahkan dispatcher di router. Jangan mengubah router sendiri tanpa persetujuan.

API route hanya parsing/validasi request HTTP dan memanggil fungsi bisnis Products. Jangan menulis SQL bisnis ulang di route.

## 8. Web GUI — tanggung jawab Bahram

Buat halaman yang sesuai dengan layout yang sudah ada:
- Sidebar/navigasi konsisten.
- Header “Manajemen Barang”.
- Tabel barang.
- Search/filter.
- Tombol tambah barang.
- Form/modal tambah dan edit.
- Konfirmasi nonaktifkan.
- Loading state, empty state, error state, dan success feedback.
- Tampilkan harga dengan format Rupiah.
- Tampilkan stok dan status aktif/nonaktif.
- Jangan menampilkan tombol edit stok.
- Gunakan class dari `web/assets/css/style.css` dan minta Haliq untuk style global baru bila perlu.
- Gunakan `window.MINIPOS_API.apiRequest()` dari `web/assets/js/api.js`.
- Jangan membuat fetch client sendiri.
- Jangan menggunakan `innerHTML` untuk data nama/kode produk yang berasal dari DB tanpa escaping aman; utamakan `textContent`/DOM API.
- Jangan meletakkan aturan validasi bisnis hanya di browser; Bash tetap memvalidasi.

## 9. To-do list wajib

### A. Audit
- [ ] Baca `README.md`, `docs/ARCHITECTURE.md`, `docs/DATABASE.md`, `docs/TEAM_TASKS.md`.
- [ ] Baca file Products dan core helper aktual.
- [ ] Periksa git status/branch.
- [ ] Catat function contract dan current test.

### B. Business logic Bash
- [ ] Periksa idempotent source guard (hindari definisi ulang bila file di-source berulang).
- [ ] Validasi panjang teks sesuai kolom.
- [ ] Tolak whitespace-only, newline/control character, angka negatif, non-numeric, overflow.
- [ ] Cek duplicate code dan tangani race/unique constraint.
- [ ] Pastikan create set stock=0.
- [ ] Pastikan update tidak mengubah stock/is_active.
- [ ] Pastikan delete soft delete.
- [ ] Pastikan output JSON valid untuk satu record dan list kosong.
- [ ] Pastikan return codes tepat.

### C. CLI
- [ ] Lihat barang aktif.
- [ ] Tambah barang.
- [ ] Cari barang.
- [ ] Ubah barang dengan default nilai saat ini.
- [ ] Konfirmasi sebelum soft delete.
- [ ] Lihat semua barang.
- [ ] Lihat stok menipis.
- [ ] Tampilkan error yang mudah dipahami.
- [ ] CLI memanggil fungsi bisnis yang sama, tidak menulis SQL sendiri.

### D. API route
- [ ] Implementasikan route functions Products.
- [ ] Validasi method, parameter, JSON types.
- [ ] Terapkan session dan CSRF lewat router.
- [ ] Gunakan `api_set_success` / `api_set_error`.
- [ ] Kirim route contract ke Haliq untuk dispatcher.

### E. Web
- [ ] Lengkapi `web/pages/products.html`.
- [ ] Lengkapi `web/assets/js/modules/products.js`.
- [ ] Gunakan `api.js` bersama.
- [ ] Pastikan ID selector HTML sama dengan JS.
- [ ] Lengkapi empty/loading/error/success state.
- [ ] Responsive untuk layar kecil.
- [ ] Tidak ada business SQL/price calculation di JS.

### F. Tests
- [ ] Unit/static tests di `tests/modules/products.sh`.
- [ ] Create valid.
- [ ] Duplicate code.
- [ ] Name/code kosong.
- [ ] Price dan min_stock invalid/range.
- [ ] List active/inactive/all.
- [ ] Search exact substring.
- [ ] Low-stock filter.
- [ ] Update tidak mengubah stock.
- [ ] Soft delete.
- [ ] DB failure handling.
- [ ] Products Web route contract/static checks.

## 10. Perintah pengujian

Jalankan dari Git Bash atau Bash di root repository:

```bash
bash -n lib/modules/products.sh
bash -n cli/modules/products.sh
bash -n lib/api/routes/products.sh
bash -n tests/modules/products.sh
```

Jika bootstrap sudah tersedia:

```bash
bash tests/bootstrap_smoke.sh
source lib/bootstrap.sh
declare -F product_create product_list product_find product_update product_delete
db_ping && echo "DATABASE CONNECTED"
```

Tes integrasi yang sudah tersedia:

```bash
bash tests/manual_products_crud.sh
```

CLI langsung:

```bash
source lib/bootstrap.sh
source cli/modules/products.sh
cli_products_menu
```

atau login aplikasi:

```bash
bash bin/pos.sh
```

## 11. Keterbatasan uji Web di Windows — wajib dipahami

Saya menggunakan Windows 11 + Git Bash + Laragon/MySQL untuk tes CLI. Saya tidak memiliki Linux/Apache CGI di komputer ini.

Karena itu:
- Kamu harus tetap menyelesaikan HTML, JS, dan API route.
- AI harus memeriksa syntax JavaScript, selector, URL, action, payload, response shape, CSRF flow, dan konsistensi HTML/JS.
- Jika `node` tersedia, jalankan `node --check web/assets/js/modules/products.js`.
- Jangan mengklaim Products Web end-to-end sudah teruji hanya karena HTML bisa dibuka.
- Buat **Haliq Integration Handoff**: route contract, action router yang diperlukan, cara deploy, curl/browser test, expected response, dan daftar hal yang Haliq harus verifikasi di Ubuntu Apache.
- Haliq yang melakukan runtime test CGI final.

## 12. Git

Gunakan branch:
`feature/products`

Jangan commit ke `main`. Jangan mengubah file shared tanpa izin. Sebelum commit:
```bash
git status
git diff --check
git diff
```
Saran commit:
```bash
git add lib/modules/products.sh cli/modules/products.sh lib/api/routes/products.sh web/pages/products.html web/assets/js/modules/products.js tests/modules/products.sh
git commit -m "feat(products): complete product management module"
```

Jangan commit `config/database.conf`.

## 13. Memori AI

Jika tersedia persistent memory, simpan bahwa saya Bahram, pemilik modul `products`, fungsi/folder/API/schema mengikuti MASTER_CONTEXT, saya memakai Windows 11 + Git Bash + Laragon/MySQL dan dapat menguji CLI/database tetapi runtime Apache CGI diuji Haliq di Ubuntu. Jangan simpan password. Jika memory tidak tersedia, jelaskan dan berikan context handoff.

## 14. Cara memulai

Mulai dengan:
1. Konfirmasi saya Bahram.
2. Periksa repository/file aktual.
3. Sebutkan bagian Products yang sudah ada dan masih placeholder.
4. Tampilkan To-do list berurutan.
5. Mulai dari audit `lib/modules/products.sh` dan helper DB sebelum menambah fitur.
6. Jangan membuat seluruh modul sekaligus tanpa menjelaskan tiap bagian.
