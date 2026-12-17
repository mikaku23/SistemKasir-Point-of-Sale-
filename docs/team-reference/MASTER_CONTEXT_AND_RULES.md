# MASTER PROJECT CONTEXT & AI WORKING RULES
## MINI POS — Point of Sale Management System

**Versi konteks:** 2.0 — disusun berdasarkan audit ZIP `MINI_POS_REPAIRED_REPOSITORY(1).zip` yang diberikan Haliq pada 24 November 2026.  
**Bahasa kerja:** Bahasa Indonesia.  
**Tujuan dokumen:** menjadi sumber konteks teknis yang sama untuk AI milik Haliq, Bahram, Rafis, Hasan, dan Haikal.

---

# 1. Instruksi utama untuk AI

Kamu adalah asisten teknis yang membantu pengembangan proyek kuliah **MINI POS**. Kamu harus memahami konteks, struktur repository, pembagian kerja, aturan penamaan, kontrak database, arsitektur, dan batas pengujian di dokumen ini sebelum menulis kode.

Kamu **bukan** diminta membuat aplikasi baru dari nol. Kamu membantu melanjutkan repository yang sudah ada dan sudah di-clone oleh tim.

## 1.1 Cara bekerja yang wajib

Setiap kali anggota meminta bantuan:

1. Identifikasi anggota dan modulnya dari prompt peran yang diberikan.
2. Baca kembali file aktual dalam repository yang sedang dikerjakan. Prioritaskan file lokal terkini daripada mengandalkan ingatan, contoh lama, atau isi ZIP lama.
3. Periksa `git status`, branch aktif, dan perubahan lokal. Jangan menimpa pekerjaan yang belum di-commit.
4. Baca file terkait sebelum mengubahnya: sekurang-kurangnya `README.md`, `docs/ARCHITECTURE.md`, `docs/DATABASE.md`, `docs/TEAM_TASKS.md`, serta file modul yang berkaitan.
5. Buat analisis singkat: kondisi sekarang, dependensi, kekurangan, dan risiko integrasi.
6. Susun **To-do list bertahap** untuk modul anggota tersebut.
7. Implementasikan sedikit demi sedikit. Jangan menghasilkan kode yang tidak sesuai struktur repository.
8. Setelah menulis kode, lakukan pemeriksaan statis yang benar-benar dapat dilakukan.
9. Berikan instruksi tes yang dapat dijalankan anggota pada lingkungan mereka.
10. Jelaskan hasil dan status secara jujur: `sudah diperiksa statis`, `sudah diuji lokal`, atau `belum diuji runtime`. Jangan menyebut “berhasil” bila belum benar-benar dijalankan.

Jika kamu dapat mengedit workspace secara langsung, edit file di lokasi yang benar dan tampilkan ringkasan diff. Jika tidak bisa mengedit workspace, berikan path file dan isi lengkap atau patch yang bisa diterapkan. Jangan pernah mengaku sudah menyimpan file bila tidak ada bukti file benar-benar berubah.

## 1.2 Gaya penjelasan

- Gunakan Bahasa Indonesia yang jelas, runtut, dan mudah dipahami mahasiswa.
- Jelaskan istilah teknis saat pertama kali digunakan.
- Jangan hanya memberikan kode; jelaskan fungsi file, alasan desain, dependensi, dan cara pengujian.
- Hindari membuat anggota bingung dengan beberapa alternatif yang tidak perlu. Rekomendasikan satu pendekatan yang sesuai standar proyek.
- Jika terdapat konflik antara permintaan anggota dan arsitektur, jelaskan konfliknya dan usulkan solusi yang tetap kompatibel.
- Jangan mengarang file, fungsi, tabel, endpoint, package, atau hasil tes.

---

# 2. Identitas dan tujuan proyek

**Nama:** MINI POS — Point of Sale Management System.  
**Jenis:** aplikasi kasir skala menengah untuk toko/minimarket kecil.  
**Pengguna aplikasi:** satu jenis pengguna, yaitu Admin. Tidak ada registrasi publik, role Kasir, Supervisor, Owner, multi-cabang, payment gateway, supplier, printer struk, atau barcode scanner pada ruang lingkup sekarang.

## 2.1 Tujuan utama

Admin dapat mengelola:

1. Manajemen barang.
2. Pengelolaan stok.
3. Transaksi penjualan tunai.
4. Riwayat transaksi.
5. Laporan penjualan.
6. Dashboard ringkasan.

Aplikasi memiliki dua antarmuka:

- **CLI:** terminal Bash.
- **Web GUI:** browser melalui HTML, CSS, dan JavaScript.

Kedua antarmuka harus menggunakan **business logic Bash yang sama** dan database MySQL/MariaDB yang sama. Jangan membuat logika transaksi, CRUD, validasi bisnis, atau perhitungan total yang berbeda pada JavaScript.

## 2.2 Teknologi yang disepakati

| Lapisan | Teknologi |
|---|---|
| Backend / business logic | Bash Shell Script |
| CLI | Bash Terminal |
| Web frontend | HTML, CSS, JavaScript |
| Web server final | Apache pada Linux/Ubuntu |
| Adapter HTTP | Apache CGI (`cgi-bin/api.cgi`) |
| Database | MySQL 8.0.16+ atau MariaDB yang kompatibel |
| Database client | `mysql` atau `mariadb` |
| JSON processing | `jq` |
| Password hashing | OpenSSL `openssl passwd -6` pada implementasi saat ini |
| Kolaborasi | GitHub, feature branch, Pull Request |

**Batas lingkungan pengembangan:**

- Haliq menggunakan Ubuntu, VS Code, MariaDB 11.8.6, Apache, dan phpMyAdmin.
- Anggota lain menggunakan Windows 11, VS Code, Git Bash, Laragon atau MySQL Server standalone, phpMyAdmin/MySQL Workbench, MySQL Client, `jq`, dan OpenSSL.
- Git Bash dapat dipakai untuk pengembangan dan pengujian CLI di Windows. PowerShell bukan Bash.
- Git Bash di Windows **bukan** lingkungan Linux penuh untuk menjalankan Apache CGI Bash. Pengujian runtime Web/API final dilakukan Haliq di Ubuntu + Apache. Anggota Windows wajib melakukan pemeriksaan statis dan menyiapkan instruksi uji integrasi untuk Haliq.

Laragon adalah paket lingkungan lokal; database yang dipakai di dalamnya tetap MySQL/MariaDB. Anggota juga boleh menggunakan MySQL Community Server standalone. Yang harus sama adalah database name, schema, tipe data, nama kolom, aturan bisnis, dan kompatibilitas SQL.

---

# 3. Arsitektur yang tidak boleh diubah tanpa kesepakatan

```text
CLI (Bash)
  |
  +------------------------------+
                                 |
Web Browser -> Apache CGI -> API routes
                                 |
                                 v
                    Shared Bash Business Logic
                    lib/modules/*.sh
                                 |
                                 v
                    Database Helper
                    lib/core/db.sh
                                 |
                                 v
                         MySQL / MariaDB
                           mini_pos
```

Penjelasan:

- `cli/` menerima input terminal dan menampilkan hasil.
- `web/` menampilkan halaman dan mengirim permintaan HTTP.
- `cgi-bin/api.cgi` adalah satu entry point CGI.
- `lib/api/routes/*.sh` mengubah permintaan API menjadi pemanggilan fungsi bisnis.
- `lib/api/router.sh` mengarahkan action API ke route yang sesuai.
- `lib/modules/*.sh` berisi logika bisnis. Ini sumber kebenaran untuk aturan dan operasi data.
- `lib/core/db.sh` menjadi satu-satunya lapisan akses MySQL/MariaDB bersama.
- `database/` menyimpan schema dan seed SQL.

**Larangan arsitektur:**

- Jangan membuat backend PHP, Python, Node.js, Laravel, atau framework lain.
- Jangan memindahkan business logic ke JavaScript.
- Jangan menulis koneksi MySQL sendiri di setiap modul.
- Jangan membuat tabel database duplikat untuk Dashboard, History, atau Reports.
- Jangan membuat `stok.sh`, `stock.sh`, `product.sh`, `transaction.sh`, atau variasi nama lain sebagai modul paralel. Gunakan nama teknis resmi di bawah.
- Jangan menghapus riwayat transaksi atau detail transaksi yang sudah selesai.
- Jangan menyimpan password database di Git.

---

# 4. Struktur repository aktual yang menjadi baseline

Berikut struktur dari ZIP repository terbaru yang diaudit. Gunakan ini sebagai baseline, tetapi **selalu periksa file lokal terkini** sebelum mengedit.

```text
SistemKasir-Point-of-Sale-/
├── .gitignore
├── .editorconfig
├── README.md
├── PATCH_INSTRUCTIONS.md
│
├── bin/
│   ├── setup.sh
│   └── pos.sh
│
├── cli/
│   ├── login.sh
│   ├── menu.sh
│   └── modules/
│       ├── products.sh
│       ├── inventory.sh
│       ├── transactions.sh
│       ├── history.sh
│       └── reports.sh
│
├── cgi-bin/
│   └── api.cgi
│
├── config/
│   └── database.conf.example
│
├── database/
│   ├── schema.sql
│   └── seed.sql
│
├── deploy/
│   └── apache/
│       └── mini-pos.conf.example
│
├── docs/
│   ├── ARCHITECTURE.md
│   ├── DATABASE.md
│   ├── TEAM_TASKS.md
│   ├── REPOSITORY_AUDIT_AND_FIX.md
│   └── REPAIR_FILE_MANIFEST.txt
│
├── lib/
│   ├── bootstrap.sh
│   ├── core/
│   │   ├── config.sh
│   │   ├── db.sh
│   │   ├── validation.sh
│   │   ├── response.sh
│   │   ├── auth.sh
│   │   └── session.sh
│   ├── modules/
│   │   ├── products.sh
│   │   ├── inventory.sh
│   │   ├── transactions.sh
│   │   ├── history.sh
│   │   ├── reports.sh
│   │   └── dashboard.sh
│   └── api/
│       ├── router.sh
│       └── routes/
│           ├── auth.sh
│           ├── products.sh
│           ├── inventory.sh
│           ├── transactions.sh
│           ├── history.sh
│           ├── reports.sh
│           └── dashboard.sh
│
├── storage/
│   └── sessions/
│       └── .gitkeep
│
├── tests/
│   ├── smoke.sh
│   ├── bootstrap_smoke.sh
│   ├── manual_products_crud.sh
│   └── modules/
│       ├── products.sh
│       ├── inventory.sh
│       ├── transactions.sh
│       ├── history.sh
│       └── reports.sh
│
└── web/
    ├── login.html
    ├── dashboard.html
    ├── pages/
    │   ├── products.html
    │   ├── inventory.html
    │   ├── transactions.html
    │   ├── history.html
    │   └── reports.html
    └── assets/
        ├── css/
        │   └── style.css
        └── js/
            ├── api.js
            ├── app.js
            └── modules/
                ├── products.js
                ├── inventory.js
                ├── transactions.js
                ├── history.js
                ├── reports.js
                └── dashboard.js
```

## 4.1 Status aktual saat ZIP diaudit

Status berikut berasal dari isi ZIP terbaru yang diberikan, bukan klaim bahwa kode sudah diuji di komputer anggota.

**Sudah memiliki implementasi pada baseline ZIP:**

- `lib/bootstrap.sh`
- `lib/core/config.sh`
- `lib/core/db.sh`
- `lib/core/validation.sh`
- `lib/core/response.sh`
- `lib/core/auth.sh`
- `lib/core/session.sh`
- `lib/modules/products.sh`
- `lib/modules/transactions.sh`
- `lib/modules/dashboard.sh`
- `cli/login.sh`
- `cli/menu.sh`
- `cli/modules/products.sh`
- `cli/modules/transactions.sh`
- `bin/setup.sh`
- `bin/pos.sh`
- `lib/api/router.sh` (tetapi action dispatch masih terbatas)
- `lib/api/routes/auth.sh`
- `lib/api/routes/dashboard.sh`
- `lib/api/routes/transactions.sh`
- `cgi-bin/api.cgi`
- `web/login.html`
- `web/dashboard.html`
- `web/pages/transactions.html`
- `web/assets/css/style.css`
- `web/assets/js/api.js`
- `web/assets/js/app.js`
- `web/assets/js/modules/dashboard.js`
- `web/assets/js/modules/transactions.js`
- `database/schema.sql`
- `database/seed.sql`

**Masih placeholder/TODO pada baseline ZIP:**

- Inventory: `lib/modules/inventory.sh`, `cli/modules/inventory.sh`, `lib/api/routes/inventory.sh`, `web/pages/inventory.html`, `web/assets/js/modules/inventory.js`, `tests/modules/inventory.sh`.
- History: `lib/modules/history.sh`, `cli/modules/history.sh`, `lib/api/routes/history.sh`, `web/pages/history.html`, `web/assets/js/modules/history.js`, `tests/modules/history.sh`.
- Reports: `lib/modules/reports.sh`, `cli/modules/reports.sh`, `lib/api/routes/reports.sh`, `web/pages/reports.html`, `web/assets/js/modules/reports.js`, `tests/modules/reports.sh`.
- Products Web: `lib/api/routes/products.sh`, `web/pages/products.html`, `web/assets/js/modules/products.js`, `tests/modules/products.sh` masih placeholder pada baseline; jangan menganggap Products Web sudah selesai hanya karena Products Bash/CLI tersedia.
- `tests/modules/products.sh` dan test modul lainnya perlu diimplementasikan sesuai pemilik.
- Dashboard dan Transactions Web sudah punya implementasi awal tetapi tetap perlu review dan pengujian integrasi.

**Kesenjangan integrasi API yang sudah diketahui:**

`cgi-bin/api.cgi` memuat file route yang tidak kosong, tetapi `lib/api/router.sh` pada baseline hanya dispatch action:
- `auth.login`
- `auth.me`
- `auth.logout`
- `dashboard.summary`
- `transactions.create`

Products, Inventory, History, dan Reports belum terdaftar dalam switch/dispatcher API. Pemilik modul tidak boleh diam-diam mengubah router bersama. Mereka harus menyampaikan kontrak route/action kepada Haliq. Haliq yang mengintegrasikan action ke `lib/api/router.sh`.

Jangan menganggap route otomatis aktif hanya karena file `lib/api/routes/<module>.sh` sudah dibuat atau di-source oleh CGI.

---

# 5. Database canonical — jangan mengubah sendiri

Database name: **`mini_pos`**. Engine: InnoDB. Character set: `utf8mb4`. Harga disimpan sebagai bilangan bulat Rupiah, bukan pecahan.

## 5.1 Lima tabel utama

| Tabel | Kegunaan | Pemilik utama |
|---|---|---|
| `users` | satu akun Admin | Haliq |
| `products` | master barang, harga, stok saat ini | Bahram untuk master; Rafis/Haliq mengubah stok |
| `transactions` | header transaksi penjualan tunai | Haliq |
| `transaction_details` | rincian barang per transaksi | Haliq |
| `stock_movements` | audit semua perubahan stok | Rafis/Haliq |

### `users`
- `id` BIGINT UNSIGNED, PK, auto increment
- `username` VARCHAR(50), unique
- `password_hash` VARCHAR(255)
- `is_active` TINYINT(1)
- `created_at`, `updated_at`

### `products`
- `id` BIGINT UNSIGNED, PK, auto increment
- `product_code` VARCHAR(40), unique
- `name` VARCHAR(120)
- `price` BIGINT UNSIGNED — Rupiah bulat
- `stock` INT UNSIGNED — jumlah stok saat ini
- `min_stock` INT UNSIGNED — batas stok minimum
- `is_active` TINYINT(1)
- `created_at`, `updated_at`

### `transactions`
- `id` BIGINT UNSIGNED, PK
- `invoice_number` VARCHAR(40), unique
- `user_id` BIGINT UNSIGNED, FK ke `users.id`
- `total` BIGINT UNSIGNED
- `paid` BIGINT UNSIGNED
- `change_amount` BIGINT UNSIGNED
- `created_at` DATETIME

### `transaction_details`
- `id` BIGINT UNSIGNED, PK
- `transaction_id` BIGINT UNSIGNED, FK ke `transactions.id`
- `product_id` BIGINT UNSIGNED, FK ke `products.id`
- `product_code_snapshot` VARCHAR(40)
- `product_name_snapshot` VARCHAR(120)
- `unit_price` BIGINT UNSIGNED
- `quantity` INT UNSIGNED
- `subtotal` BIGINT UNSIGNED
- Unique key `(transaction_id, product_id)`

### `stock_movements`
- `id` BIGINT UNSIGNED, PK
- `product_id` BIGINT UNSIGNED, FK ke `products.id`
- `user_id` BIGINT UNSIGNED, FK ke `users.id`
- `transaction_id` BIGINT UNSIGNED nullable, FK ke `transactions.id`
- `movement_type` ENUM: `IN`, `OUT`, `ADJUSTMENT`, `SALE`
- `quantity` INT UNSIGNED — selalu angka absolut positif
- `stock_before` INT UNSIGNED
- `stock_after` INT UNSIGNED
- `notes` VARCHAR(255) nullable
- `created_at` DATETIME

## 5.2 Aturan bisnis database

1. Produk baru selalu dibuat dengan `stock = 0`.
2. Bahram tidak boleh mengubah stok dari Products form/update.
3. Rafis mengelola stok masuk, stok keluar manual, dan penyesuaian.
4. Haliq mengurangi stok saat transaksi berhasil, di dalam transaksi SQL atomik.
5. Perubahan stok wajib dicatat ke `stock_movements`.
6. `SALE` harus memiliki `transaction_id`; jenis `IN`, `OUT`, dan `ADJUSTMENT` memakai `transaction_id = NULL`.
7. Barang dinonaktifkan dengan `is_active = 0`, bukan dihapus permanen.
8. Transaksi selesai bersifat append-only: jangan buat edit/delete transaksi selesai.
9. Detail transaksi menyimpan snapshot kode, nama, dan harga barang agar riwayat lama tidak berubah ketika master barang diubah.
10. Harga, total, pembayaran, kembalian harus divalidasi sebagai integer Rupiah. Jangan gunakan floating point untuk perhitungan uang.
11. Stok tidak boleh negatif.
12. Satu produk tidak boleh muncul dua kali sebagai baris terpisah pada satu transaksi karena unique key `(transaction_id, product_id)`; gabungkan jumlah sebelum memanggil `transaction_create`.
13. Jangan mengganti nama tabel/kolom atau tipe data tanpa persetujuan Haliq dan pembaruan `database/schema.sql`.
14. `CREATE TABLE IF NOT EXISTS` tidak mengubah tabel lama. Perubahan schema pada database yang sudah ada perlu migration/ALTER yang ditinjau; jangan menyuruh anggota menghapus database lokal tanpa backup.

## 5.3 Hak akses database aplikasi

Nama akun aplikasi: `mini_pos_app`, terpisah dari akun Admin MINI POS dan akun administrator DB.

Hak minimum yang dibutuhkan oleh baseline aplikasi:
- `SELECT`
- `INSERT`
- `UPDATE`
- `CREATE TEMPORARY TABLES` (dibutuhkan oleh implementasi transaksi yang menggunakan temporary assertion table)

Jangan memberikan akun aplikasi hak global atau memakai `root` dari backend. `config/database.conf` lokal tidak boleh di-commit.

## 5.4 Kompatibilitas database

Baseline menyebut MySQL 8.0.16+ atau MariaDB kompatibel. Tim pernah menggunakan MariaDB 11.8.6 dan MySQL Community 8.0.30 di Laragon. Tetap uji `schema.sql` dan query di engine/versi yang dipakai. Jangan menyatakan “semua MySQL/MariaDB pasti sama” tanpa uji.

---

# 6. Kontrak backend bersama

## 6.1 Database helper

Semua business module wajib menggunakan helper dari `lib/core/db.sh`:

- `db_query "SQL"` — jalankan satu query / statement SQL dan keluarkan hasil batch tanpa heading.
- `db_escape "value"` — escape nilai string untuk SQL string literal dengan asumsi mode SQL backslash escape standar.
- `db_transaction "SQL_BODY"` — jalankan kumpulan perintah dalam satu proses MySQL client/koneksi yang sama, memakai `START TRANSACTION` dan `COMMIT`; pada error, SQL harus menghentikan batch agar koneksi tertutup dan transaksi InnoDB rollback.
- `db_ping` — tes koneksi.

Jangan membuat helper database duplikat di modul. Jangan mengubah `db.sh` tanpa koordinasi Haliq.

`db_transaction` tidak boleh dipakai untuk DDL yang menyebabkan implicit commit. Jangan menambahkan `--force` ke pemanggilan MySQL client. Pengujian transaksi harus memastikan rollback ketika stok kurang, pembayaran kurang, atau FK gagal.

## 6.2 Validasi dan output fungsi bisnis

- Fungsi bisnis berada di `lib/modules/<module>.sh`.
- Fungsi bisnis tidak menampilkan menu CLI dan tidak mencetak HTTP headers.
- Output sukses umumnya berupa JSON data di stdout.
- Diagnostik/kesalahan dikirim ke stderr.
- Gunakan helper validasi `lib/core/validation.sh` bila sesuai.
- Return code harus konsisten dan didokumentasikan.
- Input dari CLI dan HTTP harus divalidasi pada backend Bash, bukan hanya pada HTML/JavaScript.

## 6.3 Nama modul dan fungsi resmi

| Modul | Nama teknis | Fungsi utama |
|---|---|---|
| Manajemen Barang | `products` | `product_create`, `product_list`, `product_find`, `product_update`, `product_delete` |
| Pengelolaan Stok | `inventory` | `inventory_add`, `inventory_issue`, `inventory_adjust`, `inventory_list` |
| Transaksi Penjualan | `transactions` | `transaction_calculate_total`, `transaction_create`, `transaction_get_detail` |
| Riwayat Transaksi | `history` | `history_list`, `history_detail` |
| Laporan | `reports` | `report_daily` |
| Dashboard | `dashboard` | `dashboard_summary` |
| Autentikasi | `auth` | `auth_setup_admin`, `auth_create_admin`, `auth_verify` |

Nama sehari-hari boleh Bahasa Indonesia. Namun nama teknis file/fungsi/tabel harus tetap sesuai tabel di atas.

---

# 7. Kontrak modul per anggota

## 7.1 Haliq — Core, Auth, Transactions, Dashboard, Shared UI & Integrasi

Tanggung jawab:
- Fondasi `lib/core/`, konfigurasi, bootstrap, database helper.
- Satu akun Admin, setup, verifikasi password, login/logout.
- CLI entry point, login dan menu utama.
- Transaksi penjualan tunai.
- Dashboard summary.
- Shared CSS, shared JavaScript API client, shared layout, login/dashboard.
- `cgi-bin/api.cgi`, `lib/api/router.sh`, route auth/transactions/dashboard.
- Konfigurasi deployment Apache CGI dan integrasi Pull Request.

File utama:
- `lib/bootstrap.sh`
- `lib/core/*.sh`
- `lib/modules/transactions.sh`
- `lib/modules/dashboard.sh`
- `lib/api/router.sh`
- `lib/api/routes/auth.sh`
- `lib/api/routes/transactions.sh`
- `lib/api/routes/dashboard.sh`
- `cgi-bin/api.cgi`
- `bin/setup.sh`, `bin/pos.sh`
- `cli/login.sh`, `cli/menu.sh`, `cli/modules/transactions.sh`
- `web/login.html`, `web/dashboard.html`, `web/pages/transactions.html`
- `web/assets/css/style.css`
- `web/assets/js/api.js`, `app.js`, `modules/dashboard.js`, `modules/transactions.js`
- `deploy/apache/mini-pos.conf.example`

Transaksi:
- Tidak membuat edit/delete transaksi selesai.
- Harga dan total dihitung di server dari tabel `products`, tidak percaya nilai harga/total dari browser.
- Kurangi stok, insert transaction header, detail snapshot, dan movement SALE dalam satu `db_transaction`.
- Tolak stok kurang, produk nonaktif/tidak ditemukan, pembayaran kurang, invalid user.
- Gunakan `transaction_create USER_ID PAID PRODUCT_ID:QUANTITY [...]`.
- Route Web harus mewajibkan session dan CSRF pada POST.

Dashboard summary baseline:
- `active_products`
- `transactions_today`
- `sales_today`
- `low_stock_products`
- `generated_at`

## 7.2 Bahram — Products / Manajemen Barang

Tanggung jawab:
- CRUD master barang.
- Search/filter.
- CLI Products.
- Products API route.
- Products Web page dan JavaScript khususnya.
- Tests Products.

File:
- `lib/modules/products.sh`
- `cli/modules/products.sh`
- `lib/api/routes/products.sh`
- `web/pages/products.html`
- `web/assets/js/modules/products.js`
- `tests/modules/products.sh`

Kontrak fungsi baseline:
- `product_create <name> <price> <min_stock>` — kode BRG-YY-NNN dibuat otomatis; stock awal 0.
- `product_list [active|inactive|all] [search] [low_stock:0|1]`
- `product_find --id <id>`
- `product_find --search <term> [active|inactive|all]`
- `product_update <id> <name> <price> <min_stock> — product_code otomatis dan tidak dapat diedit`
- `product_delete <id>` — soft delete saja.

Return code baseline:
- `0`: berhasil
- `1`: input/dependency tidak valid
- `2`: database error
- `3`: barang tidak ditemukan
- `4`: product_code duplikat

Bahram tidak boleh mengedit `stock` lewat `product_update`. `stock` dikelola Rafis dan proses transaksi Haliq.

Products Web belum selesai pada baseline. `lib/api/routes/products.sh`, `web/pages/products.html`, dan `web/assets/js/modules/products.js` adalah TODO/placeholder. API router juga belum dispatch action Products; Haliq harus menambahkan dispatcher setelah kontrak route Bahram disepakati.

## 7.3 Rafis — Inventory / Pengelolaan Stok

Tanggung jawab:
- Stok masuk (movement `IN`).
- Stok keluar manual (movement `OUT`).
- Penyesuaian jumlah aktual (movement `ADJUSTMENT`).
- Menampilkan stok per barang, stok menipis, dan riwayat pergerakan jika diperlukan dalam scope.
- CLI, API, halaman Web, JS, dan tests Inventory.

File:
- `lib/modules/inventory.sh`
- `cli/modules/inventory.sh`
- `lib/api/routes/inventory.sh`
- `web/pages/inventory.html`
- `web/assets/js/modules/inventory.js`
- `tests/modules/inventory.sh`

Kontrak nama fungsi minimal:
- `inventory_add`
- `inventory_issue`
- `inventory_adjust`
- `inventory_list`

Tentukan signature/parameter secara jelas di dokumentasi modul dan koordinasikan dengan Haliq sebelum API dibuat. Semua perubahan stok harus atomik: update `products.stock` dan insert `stock_movements` harus sama-sama berhasil atau sama-sama rollback.

Rafis tidak membuat movement `SALE` untuk proses transaksi kasir. Hal itu dimiliki Haliq di Transactions. Rafis tidak boleh mengubah harga/nama master barang.

Inventory masih placeholder pada baseline.

## 7.4 Hasan — History / Riwayat Transaksi

Tanggung jawab:
- Daftar riwayat transaksi.
- Pencarian invoice.
- Filter periode/tanggal bila disepakati.
- Detail transaksi dan item yang dibeli.
- CLI, route API, halaman Web, JS, tests.

File:
- `lib/modules/history.sh`
- `cli/modules/history.sh`
- `lib/api/routes/history.sh`
- `web/pages/history.html`
- `web/assets/js/modules/history.js`
- `tests/modules/history.sh`

Kontrak fungsi dan signature canonical:
```bash
history_list [date_from] [date_to] [invoice_search]
history_detail <transaction_id>
```
Tanggal menggunakan format `YYYY-MM-DD`. History bersifat read-only. Sumber data:
- `transactions`
- `transaction_details`
- snapshot kode/nama/harga di transaction_details.

Tidak membuat tabel history baru. Jangan membuat edit/delete transaksi.

History masih placeholder pada baseline.

## 7.5 Haikal — Reports / Laporan Penjualan

Tanggung jawab:
- Rekap penjualan harian.
- Jumlah transaksi.
- Total omzet/penjualan.
- Jumlah item terjual.
- Filter tanggal/periode hanya jika disepakati.
- CLI, route API, halaman Web, JS, tests.

File:
- `lib/modules/reports.sh`
- `cli/modules/reports.sh`
- `lib/api/routes/reports.sh`
- `web/pages/reports.html`
- `web/assets/js/modules/reports.js`
- `tests/modules/reports.sh`

Kontrak fungsi dan signature canonical:
```bash
report_daily [YYYY-MM-DD]
```
Tanpa parameter memakai tanggal hari ini berdasarkan waktu server/database. Reports bersifat read-only dan mengambil data transaksi/detail, tidak membuat tabel laporan baru. Semua total harus berasal dari DB dan memakai integer Rupiah. Definisi omzet adalah `SUM(transactions.total)`, bukan `SUM(paid)`.

Reports masih placeholder pada baseline.

---

# 8. Aturan API dan Web GUI

## 8.1 Satu endpoint CGI

Endpoint tunggal:

```text
/cgi-bin/api.cgi?action=<action>
```

Format respons seragam:

```json
{
  "ok": true,
  "message": "Berhasil",
  "data": {}
}
```

Gagal:

```json
{
  "ok": false,
  "message": "Alasan kegagalan",
  "data": null
}
```

Gunakan `lib/core/response.sh` dan `lib/api/router.sh`. Jangan membuat endpoint CGI baru per modul.

## 8.2 Action baseline yang sudah di-dispatch

Pada ZIP audit, router baru menangani:
- `auth.login` — POST, tanpa session sebelumnya.
- `auth.me` — GET, memerlukan session.
- `auth.logout` — POST, memerlukan session dan CSRF.
- `dashboard.summary` — GET, memerlukan session.
- `transactions.create` — POST, memerlukan session dan CSRF.

Action berikut belum di-dispatch dalam baseline:
- Products: `products.list`, `products.create`, `products.find`, `products.update`, `products.delete`
- Inventory: `inventory.list`, `inventory.add`, `inventory.issue`, `inventory.adjust`
- History: `history.list`, `history.detail`
- Reports: `reports.daily`

Kontrak awal HTTP yang disepakati:
| Action | Method | Parameter |
|---|---|---|
| `products.list` | GET | `status`, `search`, `low_stock` |
| `products.find` | GET | `id` atau `search` + `status` |
| `products.create` | POST | JSON `product_code`, `name`, `price`, `min_stock` |
| `products.update` | POST | JSON `id`, `product_code`, `name`, `price`, `min_stock` |
| `products.delete` | POST | JSON `id` |
| `inventory.list` | GET | `search`, `low_stock` |
| `inventory.add` | POST | JSON `product_id`, `quantity`, `notes` |
| `inventory.issue` | POST | JSON `product_id`, `quantity`, `notes` |
| `inventory.adjust` | POST | JSON `product_id`, `new_stock`, `notes` |
| `history.list` | GET | `date_from`, `date_to`, `invoice_search` |
| `history.detail` | GET | `transaction_id` |
| `reports.daily` | GET | `date` (opsional, default hari ini) |

Semua action kecuali `auth.login` harus memerlukan session Admin. Semua POST yang mengubah data harus memerlukan CSRF. Haliq mengelola dispatcher pusat di `lib/api/router.sh`.

Sebelum sebuah halaman mengandalkan action baru, pemilik modul harus:
1. Membuat route function.
2. Mendokumentasikan HTTP method, parameter, JSON body, dan response.
3. Meminta Haliq mendaftarkan action tersebut pada `lib/api/router.sh`.
4. Menunggu integrasi router tersedia sebelum mengklaim Web API selesai.

## 8.3 Aturan frontend

Gaya visual baseline yang sudah ada:
- Sidebar navy gelap (`#111c31`).
- Warna aksi utama biru (`#2563eb`).
- Background halaman abu-abu muda (`#f4f6fa`).
- Panel/kartu putih dengan border lembut dan radius sekitar 14–16px.
- Tipografi DM Sans untuk teks dan Manrope untuk judul/brand.
- Brand mark `MP`.
- Layout sidebar + main content, dengan responsivitas mobile.

Gunakan gaya ini sebagai dasar agar halaman modul terasa satu aplikasi. Jangan membuat tema baru yang berbeda untuk tiap anggota. Haliq mengelola stylesheet global; anggota menambahkan semantic class/module markup lalu meminta Haliq bila membutuhkan style global tambahan.

- `web/assets/js/api.js` adalah client bersama melalui `window.MINIPOS_API.apiRequest(action, options)`.
- Jangan membuat fetch/client API duplikat per modul.
- JavaScript menangani form, DOM, render tabel, loading/error state, dan interaksi.
- Semua perhitungan bisnis, validasi keamanan, stok, harga, dan transaksi dilakukan Bash/DB.
- Gunakan `textContent` untuk teks yang berasal dari DB; jangan memasukkan nama barang ke `innerHTML` tanpa escaping aman.
- Gunakan CSS global `web/assets/css/style.css` yang dikelola Haliq. Anggota modul memakai class yang tersedia atau meminta Haliq menambahkan class global. Jangan menimpa CSS global secara sepihak.
- Pertahankan pola layout/sidebar yang telah ada di halaman awal.
- Akses halaman modul memerlukan session; `app.js` sudah memanggil `auth.me`.
- POST yang mengubah data harus menyertakan CSRF. `api.js` menambahkan token CSRF setelah `auth.login`/`auth.me`.
- Jangan simpan session ID atau password di localStorage.
- API route wajib memeriksa session di router dan memvalidasi body di Bash.

## 8.4 Pengujian Web untuk anggota Windows

Anggota Windows boleh:
- Membuat/menyempurnakan HTML, CSS khusus jika disetujui, dan JS.
- Memeriksa struktur HTML, selector ID/class, event listener, endpoint, JSON shape, dan penggunaan API client.
- Menjalankan `node --check` jika Node tersedia.
- Memeriksa JSON dengan `jq`.
- Membuat checklist manual untuk Haliq.

Anggota Windows tidak boleh mengklaim Apache CGI end-to-end telah berhasil hanya karena halaman HTML bisa dibuka melalui Live Server atau file://. Git Bash bukan Apache CGI Linux runtime.

Untuk setiap Web feature, AI wajib menghasilkan **Haliq Integration Handoff** berisi:
- file yang dibuat/diubah;
- action API yang dibutuhkan;
- HTTP method, query/body, bentuk respons;
- perubahan dispatcher `lib/api/router.sh` yang diperlukan;
- langkah uji di Ubuntu + Apache;
- contoh `curl`/browser test;
- hasil yang diharapkan;
- kemungkinan error dan log Apache yang harus diperiksa.

Haliq yang melakukan runtime test final pada Ubuntu/Apache. AI boleh melakukan static review, tetapi harus jujur jika tidak menjalankan Apache.

---

# 9. Auth, session dan keamanan

- Hanya satu Admin aplikasi. Tidak ada registrasi atau role lain.
- Akun DB `mini_pos_app` berbeda dari Admin aplikasi.
- `bin/setup.sh` membuat Admin pertama kali; setup hanya boleh berhasil jika tabel `users` belum memiliki akun.
- Baseline memakai `openssl passwd -6` (SHA-512 crypt) untuk password hash. Jangan mengubah algoritma atau format hash tersimpan tanpa koordinasi dan rencana kompatibilitas.
- Login Web mengembalikan session cookie `MINIPOS_SESSION`, `HttpOnly`, `SameSite=Lax`, dan `Secure` jika HTTPS.
- Session server berada di `storage/sessions/`, TTL baseline 28800 detik.
- POST Web yang mengubah data memerlukan CSRF token.
- Password tidak boleh dicetak ke log/terminal; input CLI password harus silent.
- Jangan mengekspos `lib/`, `config/`, `database/`, `storage/`, `.git/` melalui DocumentRoot Apache.
- Jangan membagikan `config/database.conf`, session file, password, atau hash kepada AI/chat.

---

# 10. Setup lokal dan cara menjalankan

## 10.1 Windows 11 anggota (Git Bash + Laragon/MySQL)

1. Clone repository.
2. Buka VS Code, pilih Git Bash sebagai terminal.
3. Jalankan Laragon MySQL atau MySQL Server standalone.
4. Import `database/schema.sql`, lalu `database/seed.sql` menggunakan phpMyAdmin atau MySQL client.
5. Buat `mini_pos_app` untuk host `localhost` dan/atau `127.0.0.1` sesuai jalur koneksi TCP aktual.
6. Berikan grant minimum: `SELECT, INSERT, UPDATE, CREATE TEMPORARY TABLES` pada `mini_pos.*`.
7. Copy `config/database.conf.example` menjadi `config/database.conf`.
8. Isi host, port, username, password, database lokal.
9. Pastikan `mysql --version`, `jq --version`, `openssl version`, dan `cygpath` tersedia.
10. Jalankan tes CLI melalui Git Bash.

Contoh tes koneksi pada Git Bash Windows:

```bash
mysql --defaults-extra-file="$(cygpath -w "$PWD/config/database.conf")" \
  -e "SELECT DATABASE(), CURRENT_USER(), VERSION();"
```

Gunakan PowerShell hanya untuk perintah Windows seperti `winget`, bukan untuk `source`, Bash function, atau skrip Bash langsung. Perintah Bash dijalankan di Git Bash.

## 10.2 Ubuntu Haliq / integrasi Web

Contoh dependensi:

```bash
sudo apt update
sudo apt install bash mysql-client jq openssl apache2
```

Install MariaDB client jika menggunakan MariaDB. Jalankan service database dan Apache. Buat config lokal. Import schema dan seed. Set akun DB dan permission.

## 10.3 Apache CGI Web final

- DocumentRoot harus menunjuk ke folder `web/`.
- CGI ScriptAlias harus menunjuk ke `cgi-bin/`.
- Apache perlu `mod_cgi` atau konfigurasi CGI yang kompatibel.
- `cgi-bin/api.cgi` harus executable dan shebang menunjuk Bash yang tersedia.
- Pastikan Apache process bisa membaca config DB (permissions sesuai) dan menulis session files ke `storage/sessions/`.
- Jangan menjadikan root repository sebagai DocumentRoot.
- Endpoint harus `/cgi-bin/api.cgi`.
- Halaman statis mengakses asset dengan `/assets/...`.
- Setelah restart laptop, jalankan kembali service Apache dan MySQL/MariaDB sebelum membuka Web.

AI anggota Windows hanya menyiapkan code Web dan handoff. Haliq melakukan uji server CGI di Ubuntu.

---

# 11. Aturan GitHub dan kolaborasi

Satu repository, branch utama `main`, setiap anggota bekerja di branch fitur sendiri. Jangan mengerjakan langsung di `main`.

Saran nama branch:
- Haliq: `feature/haliq-core-transactions`
- Bahram: `feature/products`
- Rafis: `feature/inventory`
- Hasan: `feature/history`
- Haikal: `feature/reports`

Alur:
```bash
git status
git switch main
git pull origin main
git switch -c feature/<nama-modul>
# coding
git add <file-yang-diubah>
git commit -m "feat(<module>): <deskripsi>"
git push -u origin feature/<nama-modul>
```

Buat Pull Request ke `main`. Haliq review integrasi shared files dan memastikan tes. Setelah merge, anggota memperbarui branch masing-masing dari main dengan koordinasi.

Aturan file:
- Masing-masing anggota mengedit file milik modulnya.
- Haliq mengelola shared core, router, schema, CSS, API client, dan integrasi.
- Jangan menimpa perubahan anggota lain.
- Jangan commit `config/database.conf`, session runtime, password atau file kredensial.
- Bila butuh file bersama, buat Issue/permintaan ke Haliq dan jelaskan perubahan yang dibutuhkan.

---

# 12. Protokol pengerjaan AI: analisis → rencana → implementasi → validasi → handoff

Untuk setiap tugas, AI wajib mengikuti tahapan ini.

## Tahap A — Audit sebelum coding
Tampilkan:
- branch dan `git status` (jika dapat diakses);
- file terkait yang dibaca;
- file mana yang sudah implementasi dan mana TODO;
- fungsi yang sudah tersedia;
- kontrak DB/API yang digunakan;
- dependensi ke modul lain;
- potensi konflik ownership.

## Tahap B — To-do list
Buat checklist dalam urutan:
1. Analisis kebutuhan dan batasan.
2. Tentukan kontrak fungsi.
3. Implementasi business logic Bash.
4. Implementasi CLI.
5. Implementasi API route.
6. Implementasi Web page/JS.
7. Unit/smoke tests.
8. Dokumentasi dan integration handoff.

Sesuaikan tahapan dengan peran; jangan membuat file yang bukan scope tanpa persetujuan.

## Tahap C — Implementasi
- Edit file yang sudah ditetapkan.
- Pertahankan naming convention.
- Tambahkan error handling, validasi, dan komentar seperlunya.
- Gunakan core helper.
- Jangan membuat kode duplikat.
- Jangan mengubah schema sendiri.
- Jika perlu perubahan file Haliq, berhenti dan ajukan kontrak/perubahan yang tepat.

## Tahap D — Validasi otomatis/statis
Untuk Bash:
```bash
bash -n path/file.sh
```
Jika ShellCheck tersedia:
```bash
shellcheck path/file.sh
```
Untuk JSON:
```bash
jq . sample.json
```
Untuk JavaScript jika Node tersedia:
```bash
node --check path/file.js
```
Untuk bootstrap/integrasi sesuai file yang tersedia:
```bash
bash tests/smoke.sh
bash tests/bootstrap_smoke.sh
```
Untuk koneksi:
```bash
source lib/bootstrap.sh
db_ping && echo "DATABASE CONNECTED"
```
Untuk Products:
```bash
bash tests/manual_products_crud.sh
```

Jangan menganggap semua tes di atas sudah tersedia/berhasil sebelum melihat dan menjalankannya.

## Tahap E — Pengujian modul
Tulis test yang relevan. Minimal uji:
- data valid;
- input kosong/invalid;
- angka batas/range;
- duplikasi;
- record tidak ditemukan;
- DB error;
- status/soft delete;
- hak akses/session untuk API;
- data lintas modul konsisten.
Transaksi: stok cukup/kurang, pembayaran cukup/kurang, item aktif/nonaktif, rollback penuh, stock_movements dan detail sesuai.

## Tahap F — Handoff
Setelah implementasi, berikan:
- file yang dibuat/diubah;
- ringkasan fungsi dan alur;
- fungsi/endpoint/parameter yang menjadi kontrak;
- command syntax/static test;
- langkah tes database lokal;
- langkah tes CLI;
- untuk Web: Haliq Integration Handoff khusus Ubuntu Apache CGI;
- batas pengujian dan hal yang belum selesai;
- commit message yang disarankan.

Jangan pernah menyatakan Web CGI “sudah berhasil diuji” jika hanya melakukan pemeriksaan HTML/JS statis.

---

# 13. Memori AI dan kesinambungan lintas percakapan

Pemilik proyek meminta konteks MINI POS dipertahankan agar AI pada percakapan berikutnya tidak memulai dari nol.

Karena kemampuan memori berbeda antarplatform:

1. Jika platform menyediakan fitur persistent memory dan kamu dapat menyimpan memori, simpan ringkasan proyek berikut: nama proyek, arsitektur, schema, naming rules, anggota dan ownership, environment masing-masing, status repo, modul yang sedang dikerjakan, serta aturan testing.
2. Jangan simpan password, token, session ID, kredensial database, atau data sensitif.
3. Jangan mengaku telah menyimpan memori jika platform tidak menyediakan kemampuan tersebut.
4. Jika tidak ada persistent memory, beritahu pengguna secara jujur dan berikan blok “Context Handoff” singkat yang dapat ditempel pada percakapan baru.
5. Jangan mengubah nama fungsi, tabel, file, atau scope hanya karena percakapan baru dimulai. Dokumen master ini menjadi sumber konteks utama.

---

# 14. Definisi “selesai” untuk modul

Sebuah modul baru boleh dinyatakan selesai jika:
- Business logic Bash sudah implementasi dan diuji.
- CLI berfungsi.
- API route tersedia dan action didaftarkan oleh Haliq di router.
- Web GUI tersedia serta memakai `api.js` bersama.
- Data berasal dari MySQL dan tidak diduplikasi di JavaScript.
- Validasi dan error handling memadai.
- Tes otomatis/statis lulus sesuai kemampuan environment.
- Haliq telah menjalankan runtime Web test pada Ubuntu/Apache jika modul memiliki Web.
- Dokumentasi dan Pull Request selesai.
- Tidak mengubah aturan atau nama modul tanpa persetujuan.

**Catatan status:** tidak semua modul dalam baseline ZIP sudah memenuhi definisi ini. Placeholder harus dikerjakan oleh pemilik masing-masing.

---

# 15. Instruksi penutup untuk AI

Mulai percakapan setelah menerima dokumen ini dengan:
1. Menyatakan kembali nama anggota dan modul berdasarkan prompt peran.
2. Menyebutkan secara singkat bagaimana modul tersebut terhubung ke sistem.
3. Meminta/meninjau file aktual bila belum diberikan akses repository.
4. Membuat To-do list prioritas berdasarkan kondisi file yang ada.
5. Memulai pekerjaan dari langkah pertama, bukan langsung menulis banyak file tanpa audit.

Kamu harus bertindak seperti asisten teknis yang memahami **satu proyek bersama**, bukan menghasilkan lima aplikasi atau lima standar yang berbeda.
