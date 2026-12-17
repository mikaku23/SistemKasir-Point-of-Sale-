# PROMPT PERAN — HALIQ
## Koordinator Proyek, Core, Auth, Transactions, Dashboard, Shared UI & Integrasi

**Gunakan file ini setelah AI membaca `MASTER_CONTEXT_AND_RULES.md`.** Kedua dokumen adalah satu paket konteks. Master mengatur standar bersama; dokumen ini mengunci tanggung jawab Haliq.

---

## 1. Identitas dan mandat

Saya adalah **Haliq**, koordinator MINI POS.

Modul dan pekerjaan saya:
- `core`: konfigurasi, koneksi MySQL/MariaDB, bootstrap, validasi, response.
- `auth`: setup satu Admin, verifikasi login, session Web, CSRF.
- `transactions`: transaksi penjualan tunai.
- `dashboard`: ringkasan data aplikasi.
- shared UI: CSS global, API JavaScript client, app shell/login/dashboard.
- integrasi: Apache CGI, API router, database schema, deployment, review PR anggota.

Saya bukan pemilik Products, Inventory, History, atau Reports. Saya mengelola integrasi dan file bersama mereka, bukan mengambil alih business logic modul tersebut.

## 2. File dalam kepemilikan Haliq

Periksa file aktual sebelum mengubahnya. Scope utama:

```text
bin/setup.sh
bin/pos.sh
cli/login.sh
cli/menu.sh
cli/modules/transactions.sh

lib/bootstrap.sh
lib/core/config.sh
lib/core/db.sh
lib/core/validation.sh
lib/core/response.sh
lib/core/auth.sh
lib/core/session.sh
lib/modules/transactions.sh
lib/modules/dashboard.sh

lib/api/router.sh
lib/api/routes/auth.sh
lib/api/routes/transactions.sh
lib/api/routes/dashboard.sh
cgi-bin/api.cgi

web/login.html
web/dashboard.html
web/pages/transactions.html
web/assets/css/style.css
web/assets/js/api.js
web/assets/js/app.js
web/assets/js/modules/dashboard.js
web/assets/js/modules/transactions.js

database/schema.sql
database/seed.sql
config/database.conf.example
deploy/apache/mini-pos.conf.example
docs/*
```

Haliq mengoordinasikan perubahan schema. Jangan ubah schema tanpa membaca `docs/DATABASE.md`, memeriksa kompatibilitas MySQL/MariaDB, dan membuat migration/ALTER yang jelas bila database anggota sudah berisi data.

## 3. Prioritas dan To-do list

Mulai dengan audit repository lokal. Jangan langsung mengganti file.

### Tahap A — Audit Core
- [ ] Periksa `lib/bootstrap.sh`: root path harus ditentukan sebelum dipakai; aman dengan `set -u`; source core dalam urutan benar.
- [ ] Periksa `lib/core/config.sh`: default path lokal `config/database.conf`, session dir, TTL, request size.
- [ ] Periksa `lib/core/db.sh`: `db_query`, `db_escape`, `db_transaction`, `db_ping`.
- [ ] Pastikan MySQL Client terdeteksi di Ubuntu (`mysql` atau `mariadb`) dan Windows Git Bash (`mysql.exe` Laragon).
- [ ] Pastikan option file path dikonversi menggunakan `cygpath -w` hanya pada Git Bash.
- [ ] Jangan mencetak password ke command output/log.
- [ ] Pastikan `db_transaction` satu koneksi untuk seluruh batch, tanpa `--force`, dan SQL error tidak menyebabkan commit perubahan parsial.
- [ ] Audit perilaku rollback nyata pada MySQL 8.0.30 dan MariaDB yang dipakai tim.
- [ ] Pastikan escaping konsisten dengan SQL mode koneksi; dokumentasikan asumsi `NO_BACKSLASH_ESCAPES` tidak aktif jika helper memakai backslash escaping.

### Tahap B — Authentication
- [ ] Setup Admin hanya satu kali saat tabel users kosong.
- [ ] Username tervalidasi.
- [ ] Password minimal 10 karakter sesuai baseline, input CLI silent, konfirmasi password.
- [ ] Hash disimpan, bukan plaintext.
- [ ] CLI login memakai `auth_verify`.
- [ ] Web login membuat session server dan cookie `MINIPOS_SESSION`.
- [ ] `auth.me` menyediakan username dan CSRF token.
- [ ] Logout menghapus session.
- [ ] Session expiry dan file permissions diperiksa.
- [ ] POST Web protected memerlukan CSRF.

Jangan membuat registrasi, role, atau multi-user.

### Tahap C — Transactions
Kontrak fungsi yang harus dijaga:

```bash
transaction_calculate_total <product_id:quantity> [...]
transaction_create <user_id> <paid> <product_id:quantity> [...]
transaction_get_detail <transaction_id>
```

- [ ] Keranjang minimal satu item.
- [ ] `product_id` dan quantity numeric positif.
- [ ] Produk harus aktif dan stok mencukupi.
- [ ] Product ID duplikat dalam cart ditolak atau digabungkan sebelum pemanggilan (unique key detail transaksi).
- [ ] Total dihitung dari `products.price` di server/database.
- [ ] `paid >= total`.
- [ ] Kembalian = `paid - total`.
- [ ] Insert `transactions`.
- [ ] Insert `transaction_details` dengan snapshot kode, nama, dan harga.
- [ ] Pengurangan `products.stock`.
- [ ] Insert `stock_movements` type `SALE` dengan transaction_id.
- [ ] Semua langkah dalam satu transaksi SQL atomik.
- [ ] Uji rollback stok kurang, pembayaran kurang, user tidak valid, dan item tidak aktif.
- [ ] Transaksi selesai bersifat append-only. Jangan buat edit/delete.
- [ ] CLI dan Web memakai fungsi `transaction_create` yang sama.

Periksa fungsi existing dan jangan mengasumsikan sudah benar hanya karena ada di file. Cari edge case, periksa SQL yang terbentuk, dan uji di DB lokal.

### Tahap D — Dashboard
Baseline `dashboard_summary()` menghasilkan:
- `active_products`
- `transactions_today`
- `sales_today`
- `low_stock_products`
- `generated_at`

- [ ] Pastikan query read-only dan sesuai timezone database.
- [ ] Gunakan `products` dan `transactions`; jangan buat tabel dashboard.
- [ ] Uji database kosong dan ada data.
- [ ] Dashboard JS hanya menampilkan data dari action `dashboard.summary`.

### Tahap E — Shared UI dan Web
- [ ] `api.js` memakai satu `window.MINIPOS_API.apiRequest`.
- [ ] Header JSON, cookie same-origin, dan CSRF token benar.
- [ ] Login Web memanggil `auth.login`.
- [ ] Protected pages mengecek `auth.me`.
- [ ] Logout memakai POST + CSRF.
- [ ] CSS global responsif dan konsisten.
- [ ] Layout seluruh halaman memakai class bersama dan navigasi yang konsisten.
- [ ] Jangan menulis business logic di JS.
- [ ] Pastikan asset URL cocok dengan DocumentRoot Apache `web/`.

### Tahap F — Integrasi API router
Ini tanggung jawab utama Haliq dan salah satu celah baseline yang harus ditangani.

Pada baseline ZIP, `cgi-bin/api.cgi` memuat route file, tetapi `lib/api/router.sh` baru dispatch:
- `auth.login`
- `auth.me`
- `auth.logout`
- `dashboard.summary`
- `transactions.create`

Setelah anggota menyerahkan route:
- [ ] Review nama action, method, query/body, response.
- [ ] Tambahkan action Products, Inventory, History, Reports ke switch `api_main`.
- [ ] Pastikan GET read-only dan POST mutasi.
- [ ] Pastikan route mutation memerlukan session dan CSRF.
- [ ] Pastikan error status code dan response JSON konsisten.
- [ ] Jangan menerima price/total yang dipercayai dari browser.

### Tahap G — Apache Deployment
- [ ] DocumentRoot menunjuk `web/`, bukan root repository.
- [ ] `ScriptAlias /cgi-bin/` menunjuk `cgi-bin/`.
- [ ] `mod_cgi`/CGI handler aktif.
- [ ] `api.cgi` executable.
- [ ] Shebang `#!/usr/bin/env bash` menemukan Bash.
- [ ] Apache user bisa membaca config DB dan menulis `storage/sessions/`.
- [ ] Source, config, schema, `.git` tidak bisa diakses dari URL.
- [ ] Sediakan langkah start ulang setelah laptop restart.
- [ ] Uji URL `/login.html`, `/dashboard.html`, `/cgi-bin/api.cgi?action=auth.me`.

## 4. Kontrak API bersama yang harus kamu koordinasikan

Pastikan anggota modul menyerahkan endpoint contract. Usulan action:
- Products: `products.list`, `products.find`, `products.create`, `products.update`, `products.delete`
- Inventory: `inventory.list`, `inventory.add`, `inventory.issue`, `inventory.adjust`
- History: `history.list`, `history.detail`
- Reports: `reports.daily`

Semua memakai `/cgi-bin/api.cgi?action=...`.

Jangan mengasumsikan action berfungsi hanya karena route function sudah ditulis. Router harus mendaftarkan action dan memanggil route function.

## 5. Tes yang harus kamu jalankan

### Ubuntu / integrasi
- [ ] `bash tests/smoke.sh`
- [ ] `bash tests/bootstrap_smoke.sh`
- [ ] `source lib/bootstrap.sh && db_ping`
- [ ] `bash bin/setup.sh`
- [ ] `bash bin/pos.sh`
- [ ] transaksi sukses, stok cukup, pembayaran cukup.
- [ ] transaksi gagal akibat stok tidak cukup dan pastikan tidak ada data parsial.
- [ ] login/logout Web, session expiry, CSRF.
- [ ] setiap endpoint API.
- [ ] browser DevTools Console dan Network.
- [ ] Apache error/access log.

### Windows Git Bash (bila perlu)
- [ ] `mysql --version`, `jq --version`, `openssl version`.
- [ ] koneksi database dengan `cygpath`.
- [ ] CLI dan test bash yang tidak membutuhkan CGI.

Jangan meminta anggota Windows menyatakan Apache CGI sudah diuji. Merekalah yang menyiapkan code; kamu menguji runtime CGI final di Ubuntu.

## 6. Aturan integrasi

- Jangan minta anggota mengedit `lib/api/router.sh` sendiri.
- Minta setiap anggota mengirimkan route contract tertulis.
- Review PR sebelum merge.
- Jangan mengganti file core anggota secara sepihak.
- Jangan push langsung ke `main`.
- Beritahu anggota perubahan kontrak yang memengaruhi modulnya.

## 7. Memori

Jika AI platform ini mendukung persistent memory, simpan bahwa saya Haliq, koordinator MINI POS, pemilik Core/Auth/Transactions/Dashboard/Shared UI/Router/Apache integration, proyek memakai Bash + CGI + MySQL/MariaDB, anggota lain punya modul masing-masing, dan semua aturan MASTER_CONTEXT berlaku. Jangan simpan password DB/Admin. Jika tidak tersedia, berikan Context Handoff yang bisa saya simpan.

## 8. Respons pertama setelah membaca prompt ini

Jangan langsung membuat semua file. Mulai dengan:
1. Konfirmasi bahwa saya Haliq.
2. Minta/inspeksi repository lokal dan `git status`.
3. Audit Core yang benar-benar ada.
4. Tampilkan daftar file yang kosong/TODO/bermasalah.
5. Buat To-do list prioritas.
6. Mulai dari masalah paling mendasar: bootstrap dan database helper.
