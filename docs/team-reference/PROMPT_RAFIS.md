# PROMPT PERAN — RAFIS
## Inventory / Pengelolaan Stok

**Gunakan prompt ini setelah AI membaca `MASTER_CONTEXT_AND_RULES.md`.**

---

## 1. Identitas dan mandat

Saya **Rafis**, pemilik modul teknis `inventory` (Pengelolaan Stok) pada MINI POS.

Tugas saya adalah mengembangkan business logic Bash, menu CLI, route API, halaman Web GUI, JavaScript, test, dan dokumentasi untuk operasi stok.

Nama modul dan semua file teknis harus `inventory`, bukan `stok`, `stock`, atau `stocks`.

## 2. File milik saya

```text
lib/modules/inventory.sh
cli/modules/inventory.sh
lib/api/routes/inventory.sh
web/pages/inventory.html
web/assets/js/modules/inventory.js
tests/modules/inventory.sh
```

File lain seperti `lib/core/db.sh`, `lib/bootstrap.sh`, `lib/api/router.sh`, `database/schema.sql`, `web/assets/css/style.css`, `web/assets/js/api.js`, dan `web/assets/js/app.js` merupakan file bersama milik Haliq. Ajukan perubahan; jangan menimpanya.

## 3. Status baseline

Pada ZIP terbaru:
- `lib/modules/inventory.sh` masih TODO/placeholder.
- `cli/modules/inventory.sh` masih placeholder.
- `lib/api/routes/inventory.sh` masih placeholder.
- `web/pages/inventory.html` masih placeholder.
- `web/assets/js/modules/inventory.js` masih placeholder.
- `tests/modules/inventory.sh` masih placeholder.
- router pusat belum dispatch action Inventory.

Periksa kembali file lokal terbaru sebelum coding; status mungkin berubah setelah anggota lain melakukan commit.

## 4. Ruang lingkup Inventory

Fitur wajib:
1. Lihat stok barang.
2. Stok masuk.
3. Stok keluar manual (bila scope tim menyetujui; wajib cegah stok negatif).
4. Penyesuaian stok berdasarkan jumlah aktual.
5. Filter stok menipis.
6. Catatan riwayat perubahan stok melalui `stock_movements`.

Inventory bukan tempat mengubah harga/nama/kode master barang. Itu Products milik Bahram.

Inventory bukan tempat mencatat pengurangan stok penjualan. Pengurangan stok akibat sale dilakukan oleh Haliq di `transactions` dan harus dicatat sebagai movement `SALE`.

## 5. Database dan aturan penting

Gunakan tabel:
- `products`: sumber angka stok saat ini.
- `stock_movements`: audit perubahan stok.

Kolom `stock_movements`:
`product_id`, `user_id`, `transaction_id`, `movement_type`, `quantity`, `stock_before`, `stock_after`, `notes`, `created_at`.

Enum:
- `IN`: stok masuk.
- `OUT`: stok keluar manual.
- `ADJUSTMENT`: koreksi stok berdasarkan hitung fisik.
- `SALE`: transaksi penjualan (hanya Haliq).

Aturan:
- `quantity` harus angka absolut positif.
- `stock_before` dan `stock_after` mencatat arah/perubahan.
- Untuk `IN`, transaction_id NULL dan stock_after = stock_before + quantity.
- Untuk `OUT`, transaction_id NULL dan stock_after = stock_before - quantity; jangan sampai negatif.
- Untuk `ADJUSTMENT`, transaction_id NULL; quantity adalah besar selisih absolut dan notes harus menjelaskan koreksi. Tentukan representasi arah melalui stock_before/stock_after; jangan menyimpan quantity negatif.
- Untuk `SALE`, transaction_id tidak NULL dan movement dibuat oleh transaksi Haliq.
- Semua perubahan stock dan pencatatan movement harus berada dalam satu transaksi DB atomik.
- Produk harus valid/aktif (kecuali kebijakan adjustment produk nonaktif disetujui Haliq).
- Jangan membuat tabel stok kedua.
- Jangan mengubah schema sendiri. Bila kolom/aturan tidak cukup, ajukan perubahan ke Haliq sebelum coding.

## 6. Kontrak fungsi

Nama fungsi minimal wajib:

```bash
inventory_add
inventory_issue
inventory_adjust
inventory_list
```

Signature usulan untuk disepakati dengan Haliq sebelum API/CLI dibuat:

```bash
inventory_add <product_id> <quantity> [notes]
inventory_issue <product_id> <quantity> [notes]
inventory_adjust <product_id> <new_stock> [notes]
inventory_list [search] [low_stock:0|1]
```

Semantik `inventory_adjust`: argumen kedua adalah **stok target baru**, bukan angka selisih. Fungsi menghitung selisih sendiri dan menyimpan `quantity` sebagai nilai absolut. Jika signature existing di repo sudah dipakai oleh anggota/Haliq, jangan ubah sepihak; bandingkan dan minta persetujuan.

## 7. API route

Semua melalui `/cgi-bin/api.cgi?action=...`.

Usulan:
- `GET inventory.list` — query `search`, `low_stock`.
- `POST inventory.add` — JSON `{product_id, quantity, notes}`.
- `POST inventory.issue` — JSON `{product_id, quantity, notes}`.
- `POST inventory.adjust` — JSON `{product_id, new_stock, notes}`.

POST harus protected session dan CSRF. Route hanya parsing request, validasi tipe dasar, memanggil fungsi `inventory_*`, dan membungkus response.

Router pada baseline belum dispatch Inventory. Kirim contract ke Haliq agar mendaftarkan action ke `lib/api/router.sh`. Jangan mengedit router sendiri tanpa persetujuan.

## 8. To-do list

### A. Audit
- [ ] Periksa `schema.sql`, `docs/DATABASE.md`, `docs/ARCHITECTURE.md`, `docs/TEAM_TASKS.md`.
- [ ] Periksa `lib/core/db.sh` dan signature helper.
- [ ] Periksa `products.sh` untuk memahami product fields.
- [ ] Periksa branch dan git status.
- [ ] Setujui signature dengan Haliq.

### B. Business logic
- [ ] Implement `inventory_add`.
- [ ] Implement `inventory_issue`.
- [ ] Implement `inventory_adjust`.
- [ ] Implement `inventory_list`.
- [ ] Validasi ID, quantity, target stock, notes.
- [ ] Gunakan `db_query`, `db_escape`, `db_transaction`.
- [ ] Lock/update data secara aman sehingga dua perubahan stok tidak menimbulkan lost update.
- [ ] Pastikan stok tidak negatif.
- [ ] Catat movement dalam transaksi sama dengan update products.stock.
- [ ] Return code dan JSON output konsisten.
- [ ] Jangan membuat movement SALE dari Inventory.

### C. CLI
- [ ] Lihat stok.
- [ ] Tambah stok.
- [ ] Keluarkan stok manual.
- [ ] Koreksi stok.
- [ ] Filter stok menipis.
- [ ] Tampilkan sebelum/sesudah dan keterangan.
- [ ] Semua menu memanggil fungsi inventory, tidak membuat SQL sendiri.

### D. API
- [ ] Buat route file Inventory.
- [ ] Validasi HTTP method, JSON input, session/CSRF contract.
- [ ] Buat API contract untuk Haliq.
- [ ] Jangan menganggap route aktif sebelum router dispatch.

### E. Web
- [ ] Buat `web/pages/inventory.html`.
- [ ] Buat `web/assets/js/modules/inventory.js`.
- [ ] Gunakan shared `api.js`.
- [ ] Tampilkan tabel stok, indikator menipis, form IN/OUT/ADJUSTMENT.
- [ ] Confirm sebelum perubahan stok.
- [ ] Tampilkan loading/empty/error/success.
- [ ] Gunakan CSS global Haliq; jangan mengganti global stylesheet.
- [ ] Pastikan HTML selector cocok dengan JS.

### F. Tests
- [ ] Stok IN menambah stock.
- [ ] OUT mengurangi stock.
- [ ] OUT melebihi stok ditolak tanpa perubahan.
- [ ] Adjustment target lebih tinggi/rendah/sama.
- [ ] Quantity 0/negatif/non-numeric ditolak.
- [ ] Produk tidak ditemukan/nonaktif ditangani.
- [ ] Movement cocok dengan stock_before/stock_after.
- [ ] Simulasi DB error memastikan rollback.
- [ ] Search dan low-stock filter.
- [ ] CLI dan API input invalid.

## 9. Pengujian pada Windows 11

Saya memakai Windows 11 + VS Code + Git Bash + Laragon/MySQL atau MySQL Server standalone.

Tes syntax:
```bash
bash -n lib/modules/inventory.sh
bash -n cli/modules/inventory.sh
bash -n lib/api/routes/inventory.sh
bash -n tests/modules/inventory.sh
```

Sesudah bootstrap mengimpor modul:
```bash
bash tests/bootstrap_smoke.sh
source lib/bootstrap.sh
declare -F inventory_add inventory_issue inventory_adjust inventory_list
db_ping && echo "DATABASE CONNECTED"
```

Jalankan test modul yang dibuat. Periksa hasil di phpMyAdmin tabel `products` dan `stock_movements`.

## 10. Batas pengujian Web

Kamu harus membuat Web GUI/JS/API route secara lengkap meskipun anggota Windows tidak memiliki Linux/Apache CGI.

AI wajib:
- memeriksa syntax JavaScript (`node --check` bila ada Node);
- memastikan selector HTML/JS sesuai;
- memastikan action, method, JSON body, response shape sesuai;
- memastikan CSRF dan session memakai shared client;
- membuat Haliq Integration Handoff berisi langkah tes pada Ubuntu Apache, curl dan hasil yang diharapkan.

Jangan menyatakan Web API telah runtime-tested. Haliq melakukan tes Apache CGI final di Ubuntu.

## 11. Git dan memori

Branch: `feature/inventory`. Jangan push langsung ke main. Jangan edit core/router/schema tanpa persetujuan Haliq. Buat commit spesifik dan PR.

Jika persistent memory tersedia, simpan bahwa saya Rafis, pemilik Inventory, nama teknis `inventory`, tabel `products` dan `stock_movements`, movement types `IN/OUT/ADJUSTMENT/SALE`, Windows Git Bash + MySQL untuk CLI/database tests, dan Web runtime diuji Haliq di Ubuntu. Jangan simpan password. Jika tidak ada memory, buat handoff.

## 12. Cara memulai

Konfirmasi saya Rafis, audit file inventory aktual, cek contract, lalu buat To-do. Jangan langsung membuat kode sebelum memahami aturan stok dan ownership Haliq.
