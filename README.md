# MINI MART — Point of Sale Administration System (v6.7.1)

## Catatan rilis v6.4.0 — Validasi jumlah terhadap stok

Pada checkout CLI, stok barang diperbarui saat ID dipilih. Jumlah yang melebihi stok langsung ditolak dan kasir dapat memasukkan ulang jumlah hingga tiga kali. Jika seluruh percobaan gagal, seluruh checkout dibatalkan sebelum kalkulasi keranjang dan pembayaran; tidak ada invoice atau pengurangan stok. Input Enter kosong membatalkan checkout. Validasi backend untuk batch, HPP, dan stok aktual tetap menjadi pemeriksaan akhir. Tidak ada perubahan database. Lihat `CHANGELOG_V6.4.0.md` dan `docs/CLI_CHECKOUT_QUANTITY_STOCK_V6_4.md`.

## Catatan rilis v6.3.0 — Prompt pembayaran CLI yang ringkas

Setelah total transaksi ditampilkan, CLI langsung meminta uang diterima tanpa heading atau pengulangan total. Peringatan percobaan baru muncul ketika nominal tidak valid atau pembayaran kurang. Perilaku tiga percobaan dan pembatalan aman tetap dipertahankan. Lihat `CHANGELOG_V6.3.0.md`.

## Catatan rilis v6.2.0 — Checkout CLI dengan tiga percobaan pembayaran

Pada transaksi CLI, nominal pembayaran yang kurang tidak langsung menggagalkan checkout. Kasir dapat memasukkan ulang nominal sampai tiga kali; setiap kekurangan menampilkan selisih dalam format Rupiah. Nominal valid yang mencukupi akan dikirim ke backend satu kali. Jika tiga percobaan tetap kurang, transaksi dibatalkan tanpa membuat invoice atau mengurangi stok. Menekan Enter kosong membatalkan pembayaran. Jika total berubah karena harga, promo, atau PPN diperbarui saat checkout, CLI meminta ulang nominal berdasarkan total terbaru dari server. Daftar barang pada checkout juga hanya menampilkan produk aktif dengan stok tersedia; produk stok 0 tidak memenuhi daftar kasir. Tidak ada perubahan database. Lihat `CHANGELOG_V6.2.0.md`.

## Catatan rilis v6.1.0 — Konvensi Kode Kosong
Nilai kode/ID yang tidak tersedia kini ditampilkan sebagai `0`, bukan tanda pisah; label gabungan tidak lagi menghasilkan nama kosong. Pusat Petunjuk menjelaskan seluruh format BRG, SUP, INV, dan BATCH beserta makna segmen angkanya. Tidak ada perubahan database. Lihat `CHANGELOG_V6.1.0.md`.

## Catatan rilis v6.0.0 — Kode Otomatis Entitas

Kode Barang (`BRG`), Supplier (`SUP`), Invoice (`INV`), dan Batch (`BATCH`) kini dibuat otomatis oleh backend Bash dari ID/tanggal setelah baris tersimpan. Kode tidak lagi dimasukkan manual melalui CLI atau Web GUI. CLI riwayat pergerakan stok menampilkan modal per unit dan total modal sebagai Rupiah. Detail lengkap format ada di `docs/CODE_FORMATS_V6.md`.

Upgrade database yang sudah berisi data dilakukan dengan `bash bin/upgrade-db-v6.sh --check`, lalu `--apply` hanya jika diperlukan. Helper membuat backup dan menormalkan kode tanpa menghapus transaksi, produk, supplier, atau batch. Panduan: `docs/UBUNTU_UPGRADE_V6.md`.

## Catatan rilis v5.3.2 — Perapian detail Supplier pada CLI

Bagian penerimaan supplier dan asal supplier per invoice kini ditampilkan sebagai blok berlabel, bukan satu baris panjang. Nilai tanggal, barang, jumlah, harga, pembelian, HPP, dan laba dibaca dalam kolom yang rapi. Format ini membungkus teks panjang untuk terminal sekitar 80 kolom. Tidak ada perubahan database atau business logic. Lihat `CHANGELOG_V5.3.2.md`.

## Catatan rilis v5.3.1 — Perbaikan tampilan CLI dan parsing laporan

Perbaikan CLI detail Supplier menjadi ringkasan terstruktur: profil, ringkasan penerimaan, dan riwayat batch dengan format Rupiah. Perbaikan penting pada parser detail laporan: kode supplier kosong pada batch historis kini diberi placeholder agar pembacaan TSV Bash tidak menggeser kolom tanggal, jumlah, modal/unit, HPP, dan laba. Tidak ada perubahan database atau migrasi.

## 0. Catatan rilis v5.3.0 — Supplier dan Rincian Keuangan

Rilis ini menambahkan jejak supplier ke rincian laporan tanpa mencampur pembelian stok dengan transaksi penjualan atau menghitung modal pembelian dua kali. Pada detail laporan, sistem menampilkan daftar penerimaan batch dari supplier (tanggal, supplier, barang, jumlah, modal/unit, nilai perolehan, expired, petugas) serta menelusuri supplier asal yang batch-nya benar-benar digunakan oleh setiap invoice berdasarkan alokasi FEFO. Jika satu transaksi mengambil stok dari beberapa batch/supplier, semua asal batch ditampilkan terpisah. Batch historis tanpa supplier diberi label tidak tercatat; sistem tidak menebak asalnya.

Nilai penerimaan supplier = jumlah diterima × biaya perolehan per unit. Nilai tersebut menambah aset persediaan dan tidak langsung mengurangi laba saat stok masuk. HPP baru diakui saat unit dari batch terjual; pengurangan stok non-penjualan tetap mengikuti perhitungan rugi stok yang sudah ada. Modul ini mencatat nilai perolehan, bukan status pelunasan atau utang supplier. Tidak ada perubahan skema database atau migrasi baru pada v5.3.

CLI dan Web GUI sama-sama menampilkan rincian pembelian supplier dan asal supplier pada alokasi transaksi ketika pengguna membuka detail laporan. Jarak antara kartu ringkasan supplier dan tabel direktori juga diperlebar. Lihat `CHANGELOG_V5.3.0.md`.

## 0. Catatan rilis v4.6

Rilis v4.6 merapikan jarak vertikal antara panel Daftar Persediaan dan Riwayat Pergerakan Stok. Jarak panel dibuat 24px pada desktop dan 18px pada layar kecil agar tidak terlihat bertabrakan. Tidak ada perubahan backend, API, atau database. Cache-buster diperbarui ke 4.6.0.

Lihat `CHANGELOG_V4.6.0.md` dan `docs/UBUNTU_INSTALL_V4.6.md`.

## Catatan rilis v4.5

Rilis v4.5 memperbaiki secara khusus kartu ringkasan Pengelolaan Stok yang masih putih pada tema gelap. Warna tidak lagi didefinisikan berulang pada CSS inline halaman; stylesheet utama mengatur latar, border, label, dan nilai dengan selector prioritas tinggi. Cache-buster diperbarui ke 4.5.0 untuk memaksa browser mengambil aset terbaru. Tidak ada perubahan database.

Lihat `CHANGELOG_V4.5.0.md` dan `docs/UBUNTU_INSTALL_V4.5.md`.

Aplikasi administrasi kasir untuk minimarket/toko kecil. MINI MART mempertahankan satu backend business logic Bash, satu database MySQL/MariaDB, dan dua antarmuka: CLI dan Web GUI.

- **Backend:** Bash (`#!/bin/bash`) dan MySQL/MariaDB.
- **CLI:** `bash bin/pos.sh`.
- **Web:** HTML, CSS, JavaScript, Apache CGI (`cgi-bin/api.cgi`).
- **UI:** Aura Cloud Inspired Clear Liquid Glass, Light/Dark, desktop-first dan responsif.

## Format Kode Otomatis v6.0

Barang `BRG-YY-NNN`, Supplier `SUP-YY-NNN`, Invoice `INV-YYMMDD-NNNN-RRR`, dan Batch `BATCH-NNNN-PPP-SSS-YYMMDD` dibuat otomatis oleh Bash berdasarkan ID serta tanggal. CLI/Web tidak meminta kode manual. Untuk database yang sudah berisi data, jalankan `bin/upgrade-db-v6.sh --check` dan `--apply` hanya bila pemeriksaan menyatakan perlu. Lihat `docs/CODE_FORMATS_V6.md` dan `docs/UBUNTU_UPGRADE_V6.md`.

## 1. Catatan rilis v4.3 — Penyempurnaan Web GUI

Rilis v4.3 dibangun dari paket Ubuntu v3.0 yang telah menjadi basis lokal. Perubahan berfokus pada konsistensi identitas Admin, pusat petunjuk di samping tombol tema, status koneksi backend Bash/CGI dan MariaDB di sidebar, perbaikan kontras Light/Dark untuk kartu stok serta pengaturan PPN/promo, dan struk pembayaran dengan unduhan PDF langsung. Rumus inti laba berbasis batch FEFO dipindahkan dari halaman laporan ke pusat petunjuk agar halaman laporan tetap ringkas. API, business logic Bash, CLI, dan skema database v3.0 tetap dipertahankan; tidak ada migrasi database baru pada v4.3.

Lihat `docs/RELEASE_V4.3.md` dan `docs/UBUNTU_INSTALL_V4.3.md` untuk instalasi source serta deployment Web GUI Apache.

## 2. Catatan rilis v3.0 — Kesimpulan Keuangan

Rilis v3.0 memfokuskan halaman Laporan Keuangan pada kesimpulan periode terlebih dahulu. Web menampilkan penjualan bersih, HPP batch terjual, laba kotor, laba bersih operasional tercatat, modal seluruh batch, modal batch periode, stok terjual/tersisa, hasil penjualan dari alokasi batch, serta nilai persediaan saat ini. Rincian batch, FEFO, pajak, promo, produk, dan grafik baru terbuka melalui tombol **Lihat Detail Laporan**. CLI juga menampilkan kesimpulan terlebih dahulu dan menyediakan pilihan untuk melihat rincian.

Rumus dibuat eksplisit: laba kotor = penjualan bersih setelah promo − HPP batch yang benar-benar terjual. Laba bersih operasional tercatat = laba kotor − beban stok non-penjualan − beban operasional. Modal awal seluruh batch ditampilkan untuk transparansi, tetapi modal unit yang belum terjual tetap menjadi persediaan/aset dan tidak dibebankan sekaligus. PPN dipisahkan dari omzet/laba karena dibayar pembeli.

Tidak ada perubahan struktur database atau migration. Lihat `docs/FINANCIAL_REPORT_V3_0.md` dan `PATCH_INSTRUCTIONS.md`.

## 3. Catatan rilis v2.2.3

Rilis v2.2.3 memperbaiki validasi payload pada endpoint `transactions.calculate` agar kompatibel dengan jq.exe yang digunakan Git Bash/MSYS. Validasi item dilakukan satu per satu dan output jq ditangkap sebelum diproses Bash. Hak akses session, CSRF, validasi tipe data, batas angka, dan perhitungan server tetap dipertahankan.

## 4. Catatan rilis v2.2

Rilis v2.2 memperjelas laporan laba per batch, rekonsiliasi omzet/HPP batch, status produk campuran pada tampilan semua barang, format Rupiah Indonesia, serta metrik uang diterima/kembalian dan saldo persediaan. **Tidak ada migration database baru** dibanding v2.1; pertahankan database yang sudah digunakan dan jangan import ulang schema atau migration.

Lihat `docs/FINANCIAL_REPORT_V3_0.md` untuk rumus laporan v3.0 dan `docs/FINANCIAL_REPORT_AND_BATCH_PROFIT_V2_2.md` untuk aturan dasar batch dan `PATCH_INSTRUCTIONS.md` untuk memperbarui source dari v2.1 tanpa mengubah database.

## 5. Arsitektur

```text
Terminal CLI (Bash) -------------------------------+
                                                   |
Browser -> Apache -> HTML/CSS/JS -> Bash CGI API ---+
                                                   |
                                                   v
                                      lib/modules/*.sh
                                                   |
                                                   v
                                            lib/core/db.sh
                                                   |
                                                   v
                                         MySQL: mini_pos
```

CLI dan Web menggunakan fungsi bisnis yang sama. JavaScript hanya mengelola tampilan dan request; harga, promo, PPN, HPP, stok, FEFO, validasi, transaksi atomik, riwayat, dan laporan diproses oleh Bash/MySQL.

## 6. Fitur dan aturan bisnis utama

### Manajemen barang
- Barang baru selalu dibuat dengan `is_active=1` dan stok awal 0.
- Daftar aktif hanya memuat barang yang tidak di-soft-delete.
- Soft delete mengubah `is_active=0`; data tidak dihapus permanen.
- Barang hanya boleh di-soft-delete ketika stoknya 0 agar stok tidak tertinggal pada produk tersembunyi.
- Menu Pulihkan menampilkan daftar soft-delete dan mengembalikan barang terpilih menjadi aktif.
- Tabel menampilkan harga asli, harga akhir, status promo, stok dan minimum stok.

### Persediaan per batch, HPP dan expired
- Setiap Stok Masuk (IN) membuat batch baru: jumlah, modal per unit, total modal, waktu masuk, tanggal kedaluwarsa dan catatan.
- **Nilai batch saat diterima** = jumlah diterima × modal per unit.
- **Nilai stok berjalan** = jumlah seluruh (sisa unit batch × modal per unit batch).
- **HPP rata-rata tertimbang yang tampil** = nilai stok berjalan ÷ total sisa unit, dibulatkan enam desimal.
- Stok keluar manual, penurunan adjustment, dan penjualan memakai FEFO: batch dengan tanggal kedaluwarsa paling dekat dipakai lebih dahulu; batch tanpa tanggal kedaluwarsa dipakai setelah batch yang memiliki tanggal.
- Penjualan menyimpan snapshot biaya batch/HPP. Perubahan modal pembelian berikutnya tidak mengubah transaksi lampau.
- Stok dianggap kedaluwarsa pada hari setelah `expires_on` (selama tanggal `expires_on`, barang masih dianggap berlaku). Unit sisa dikeluarkan otomatis dari stok dan dicatat sebagai movement `EXPIRED` beserta detail batch.
- Pembersihan expired berjalan saat CLI dimulai, pada request API yang sudah terautentikasi, sebelum operasi stok/checkout, dan dapat dijadwalkan melalui `bin/expire-stock.sh`.
- Untuk stok lama yang sudah ada sebelum batch tracking, gunakan menu **Valuasi saldo stok lama** satu kali. Fitur ini membuat batch pembuka tanpa menambah jumlah stok. Modal dan tanggal expired harus berasal dari data yang bisa dipertanggungjawabkan; jangan menebak HPP.
- Jika saldo `products.stock` berbeda dari jumlah sisa batch, sistem menolak operasi agar ketidaksesuaian tidak bertambah.

### PPN dan promo
- PPN merupakan pengaturan berversi. Pengubahan/nonaktif PPN hanya berlaku untuk transaksi baru; transaksi lama menyimpan persentase dan nominal PPN saat checkout.
- Satu produk memiliki maksimal satu promo aktif yang berlaku pada suatu waktu. Membuat promo baru menghentikan promo aktif sebelumnya untuk produk itu.
- Promo menyimpan persentase dan periode mulai/berakhir. Harga asli (`products.price`) tidak pernah ditimpa oleh promo.
- **Harga akhir** = harga asli − diskon promo per unit (pembulatan ke Rupiah penuh).
- Setelah `ends_at`, promo otomatis berstatus **Tidak berlaku lagi** dan harga akhir kembali sama dengan harga asli tanpa job yang harus mengubah master product.
- **Subtotal** = harga akhir × jumlah. **PPN** dihitung dari subtotal setelah promo. **Total bayar** = subtotal + PPN.
- Uang PPN yang dipungut dipisahkan dari omzet/laba toko pada laporan.

### Riwayat dan laporan
- Riwayat menyajikan invoice, subtotal, diskon, tarif/nominal PPN, total, pembayaran, kembalian, serta detail snapshot barang.
- Laporan periode memisahkan omzet bersih setelah promo (sebelum PPN), diskon, PPN per tarif, total pembayaran, HPP, laba kotor, beban operasional, dan nilai barang keluar non-penjualan termasuk expired.
- Jika ada HPP atau nilai pengurangan stok historis yang belum diketahui, laporan menandai perhitungan biaya belum lengkap dan tidak menganggap nilai kosong sebagai nol.
- Hasil operasional adalah hasil berdasarkan biaya yang tercatat, bukan laporan akuntansi/audit lengkap.

## 7. Persyaratan

| Komponen | Ketentuan |
|---|---|
| Bash | Bash 4+ (disarankan Bash 5) |
| Database | MySQL 8.0.16+ atau MariaDB 10.5+ dengan InnoDB |
| CLI database | `mysql` atau `mariadb` tersedia di PATH |
| JSON | `jq` |
| Password hash | `openssl` |
| Web | Apache 2.4 + CGI (`mod_cgid`) |
| Pemeriksaan JS | Node.js (opsional) |

Windows: gunakan Git Bash pada terminal VS Code untuk CLI. PowerShell bukan Bash. Untuk Web CGI gunakan Ubuntu atau WSL2 dengan Apache; Live Server dan `python -m http.server` tidak menjalankan Bash CGI.

## 8. Instalasi database

Pilih **satu** skenario berikut. Jangan menjalankan `schema.sql` dan migration pada database yang sama.

**Upgrade Ubuntu dari source/database awal ke kebutuhan v3.0:** setelah source final dipasang dan `config/database.conf` dipertahankan, gunakan `bash bin/upgrade-db-v3.sh --check`, lalu `bash bin/upgrade-db-v3.sh --apply`. Helper membackup database, memeriksa komponen v1/v2, dan hanya menerapkan migrasi yang belum ada. Panduan lengkap: `docs/UBUNTU_UPGRADE_FROM_BASE_TO_V3.md`. v3.0 sendiri tidak menambah skema; database v2 dibutuhkan karena fitur batch, FEFO, PPN, dan promo berasal dari rilis sebelumnya.

### A. Database baru / fresh install

Dari Git Bash di root folder proyek:

```bash
mysql -u root -p < database/schema.sql
mysql -u root -p mini_pos < database/seed.sql  # opsional: lima barang contoh
```

`schema.sql` adalah schema lengkap v2 dan membuat database `mini_pos`. Jangan jalankan migration v2 setelahnya.

### B. Database lama versi v1 yang sudah memiliki tabel costing dan operating_expenses

1. Ekspor backup database `mini_pos` dari phpMyAdmin.
2. Pastikan database lama sudah memiliki migration awal `20261202_add_costing_and_operating_expenses.sql` (kolom `products.average_cost`, `transaction_details.unit_cost_snapshot`, `transaction_details.cost_subtotal`, `stock_movements.unit_cost_snapshot`, `stock_movements.cost_total`, dan tabel `operating_expenses`).
3. Jalankan migration v2 **satu kali saja**:

```bash
mysql -u root -p mini_pos < database/migrations/20261217_add_batches_tax_promotions.sql
```

Jangan jalankan `schema.sql` atau `seed.sql` pada database lama yang berisi data. Migration menambahkan tabel batch/promo/PPN dan snapshot transaksi; migration menampilkan produk yang masih punya stok untuk direkonsiliasi.

Jika database lama belum memiliki costing/operating_expenses, migrasikan dulu dengan `database/migrations/20261202_add_costing_and_operating_expenses.sql` hanya bila kolom/tabel tersebut memang belum ada, lalu jalankan migration v2. Jangan menjalankan migration ALTER yang sama dua kali.

## 9. Konfigurasi koneksi

```bash
cp config/database.conf.example config/database.conf
```

Isi `config/database.conf` sesuai akun database lokal:

```ini
[client]
host=127.0.0.1
port=3306
user=mini_pos_app
password=PASSWORD_DATABASE_KAMU
database=mini_pos
default-character-set=utf8mb4
```

Gunakan akun aplikasi dengan hak minimum `SELECT, INSERT, UPDATE, CREATE TEMPORARY TABLES` pada database `mini_pos`. Hak harus diberikan ke host akun yang sama dengan hasil `CURRENT_USER()`: akun `mini_pos_app`@`localhost` berbeda dari `mini_pos_app`@`127.0.0.1`.

Untuk log `ERROR 1044` ketika fitur OUT/checkout membuat temporary table, jalankan sebagai administrator/root di phpMyAdmin (tab SQL pada level server):

```sql
GRANT SELECT, INSERT, UPDATE, CREATE TEMPORARY TABLES
ON mini_pos.* TO 'mini_pos_app'@'localhost';
FLUSH PRIVILEGES;
```

Jika `config/database.conf` memakai `host=127.0.0.1`, berikan GRANT yang sama untuk akun `mini_pos_app`@`127.0.0.1`. Panduan dan pemeriksaan lengkap ada di `docs/DATABASE_PRIVILEGES_FIX.md`. Jangan memakai `root` untuk operasi aplikasi sehari-hari. Lindungi file konfigurasi dan jangan unggah ke GitHub.

Tes koneksi dan identitas akun:

```bash
mysql --defaults-extra-file="$PWD/config/database.conf" -e "SELECT DATABASE(), CURRENT_USER(); SHOW GRANTS;"
```

Saat CLI mulai, aplikasi juga menguji hak `CREATE TEMPORARY TABLES` dan memberi pesan bantuan jika belum tersedia.

## 10. Windows — jalankan CLI di Git Bash

1. Jalankan MySQL Laragon/XAMPP.
2. Ekstrak ZIP, lalu buka folder proyek di VS Code.
3. Pilih **Terminal → New Terminal → Git Bash**.
4. Periksa tools:

```bash
bash --version
mysql --version
jq --version
openssl version
```

5. Buat `config/database.conf` seperti bagian 5.
6. Buat akun Admin pertama hanya jika tabel `users` belum memiliki Admin aktif:

```bash
bash bin/setup.sh
```

7. Jalankan CLI:

```bash
bash bin/pos.sh
```

Menu utama: Manajemen Barang, Pengelolaan Stok, Transaksi Penjualan (PPN/Promo/Checkout), Riwayat Transaksi, Laporan Keuangan, Logout.

## 11. Ubuntu — CLI dan Web GUI

Instal dependensi:

```bash
sudo apt update
sudo apt install bash mariadb-server mariadb-client jq openssl apache2 rsync
sudo systemctl enable --now mariadb apache2
```

Untuk fresh database gunakan `database/schema.sql`; untuk database lama gunakan langkah migrasi bagian 4. Setelah koneksi diatur dan Admin tersedia, CLI dijalankan dengan:

```bash
bash bin/pos.sh
```

### Deploy Apache CGI

Jalankan dari root proyek:

```bash
sudo mkdir -p /var/www/mini-pos
sudo rsync -a --exclude='.git/' --exclude='config/database.conf' --exclude='storage/sessions/*' ./ /var/www/mini-pos/
sudo cp /var/www/mini-pos/config/database.conf.example /var/www/mini-pos/config/database.conf
sudo nano /var/www/mini-pos/config/database.conf
```

Sesuaikan permission (pastikan user CLI dan grup `www-data` dapat membaca konfigurasi; session hanya untuk Apache):

```bash
sudo chown -R "$USER":www-data /var/www/mini-pos
sudo find /var/www/mini-pos -type d -exec chmod 750 {} \;
sudo find /var/www/mini-pos -type f -exec chmod 640 {} \;
sudo chmod 750 /var/www/mini-pos/cgi-bin/api.cgi /var/www/mini-pos/bin/pos.sh /var/www/mini-pos/bin/setup.sh /var/www/mini-pos/bin/expire-stock.sh
sudo chmod 640 /var/www/mini-pos/config/database.conf
sudo install -d -o www-data -g www-data -m 700 /var/www/mini-pos/storage/sessions
sudo a2enmod cgid
sudo cp /var/www/mini-pos/deploy/apache/mini-pos.conf.example /etc/apache2/sites-available/mini-pos.conf
sudo a2ensite mini-pos.conf
sudo apachectl configtest
sudo systemctl reload apache2
```

Tambahkan host lokal:

```bash
echo '127.0.0.1 mini-pos.local' | sudo tee -a /etc/hosts
```

Buka `http://mini-pos.local/login.html`. Jika terjadi error CGI, periksa:

```bash
sudo tail -f /var/log/apache2/mini-pos-error.log
```

Buat Admin pertama dari `/var/www/mini-pos` hanya jika belum ada:

```bash
cd /var/www/mini-pos
bash bin/setup.sh
```

### Jadwalkan pembersihan expired di Ubuntu (opsional)

Aplikasi juga memproses expired saat CLI dijalankan dan ketika API menerima request terautentikasi. Untuk sweep harian walaupun tidak ada aktivitas aplikasi, tambahkan cron milik user yang bisa membaca `config/database.conf`:

```bash
crontab -e
```

Contoh setiap hari pukul 00:10 waktu server:

```cron
10 0 * * * cd /var/www/mini-pos && /bin/bash bin/expire-stock.sh >> storage/expiry-cron.log 2>&1
```

Pastikan zona waktu MySQL dan sistem server sesuai zona waktu operasional toko.

## 12. Uji otomatis dan batas verifikasi

```bash
bash tests/smoke.sh
find bin cli lib cgi-bin tests -type f \( -name '*.sh' -o -name '*.cgi' \) -print0 | xargs -0 -n1 bash -n
find web -type f -name '*.js' -print0 | xargs -0 -n1 node --check
```

Smoke test memakai database mock untuk menguji aturan bisnis, API/router, validasi, Bash/JS, dan permission. Itu bukan pengganti pengujian end-to-end MySQL/MariaDB dan Apache pada komputer pengguna. Sebelum dipakai untuk transaksi sungguhan, uji stock-in, FEFO, expiry, adjustment, PPN, promo, transaksi berhasil/rollback, history, dan report pada database pengujian.

## 13. Struktur penting

- `bin/pos.sh` — entry point CLI.
- `bin/setup.sh` — membuat Admin pertama.
- `bin/expire-stock.sh` — sweep expired yang dapat dijadwalkan.
- `cli/` — menu terminal/interaksi.
- `lib/modules/` — business logic bersama untuk CLI dan Web.
- `lib/core/db.sh` — adapter database tunggal.
- `lib/api/` — routing dan API CGI.
- `cgi-bin/api.cgi` — entry point Apache CGI.
- `web/` — HTML/CSS/JavaScript.
- `database/schema.sql` — schema lengkap fresh install.
- `database/migrations/20261217_add_batches_tax_promotions.sql` — upgrade v1 ke v2, sekali saja.
- `database/migrations/20261217_add_suppliers.sql` — migrasi Supplier v5.0; untuk upgrade database v5 ke v6 gunakan helper `bin/upgrade-db-v6.sh`.
- `lib/modules/suppliers.sh` — business logic master Supplier bersama untuk CLI dan GUI.
- `tests/` — unit/mock tests dan smoke test.
- `docs/PANDUAN_BASH_DAN_HTML.md` — relasi latihan Bash dan implementasi HTML/CGI MINI POS.

Nama file dan fungsi teknis menggunakan `snake_case` serta bahasa Inggris untuk menjaga kontrak antaranggota; label UI untuk pengguna menggunakan Bahasa Indonesia.

## Catatan smoke test di Windows Git Bash

Permission session `700/600` tetap dipaksa dan diverifikasi di Linux. Git Bash berjalan di atas NTFS ACL sehingga smoke test Windows memvalidasi operasi session tetapi melewati pembandingan bit POSIX yang tidak otoritatif. Lihat `docs/WINDOWS_GIT_BASH_TESTING.md`.


## Rilis v4.3

Pembaruan 4.3 menormalkan shell navigasi di semua halaman, membuat pusat petunjuk tersedia termasuk halaman login, menstabilkan tema gelap/terang untuk kartu stok dan pengaturan transaksi yang memakai CSS lama, meningkatkan keterbacaan dan konsistensi font, menghilangkan rumus inti dari halaman laporan (rumus tetap ada di Petunjuk), serta menyempurnakan struk thermal dan PDF yang diunduh. Business logic Bash, API, CLI, dan schema database v3.0 tetap dipertahankan; v4.3 menambahkan health endpoint minimal untuk indikator koneksi.

## MINI POS v5.0 — Supplier Management

Version 5.0 adds supplier master data to CLI and Web GUI. Supplier management includes create, search/list, detail with batch receipt history, edit, deactivate, and reactivate. Deactivation is a soft-delete to keep historical batch references intact. Every new stock-in (IN) must select an active supplier; existing batches remain supplier-unassigned unless they are newly received.

For an existing v4.x database on Ubuntu, run `bash bin/upgrade-db-v5.sh --check` then `bash bin/upgrade-db-v5.sh --apply`. The helper creates a backup before applying missing schema components. See `docs/UBUNTU_INSTALL_V5.0.md` and `docs/RELEASE_V5.0.md`.
