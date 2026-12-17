# Panduan Memindahkan MINI POS dari Source Ubuntu Awal ke v3.0

> **Catatan untuk v4.3:** Dokumen ini adalah panduan historis upgrade dari source/database awal ke skema database v3.0. Untuk memasang pembaruan Web GUI v4.3 di atas proyek Ubuntu v3.0 yang sudah berjalan, gunakan `docs/UBUNTU_INSTALL_V4.3.md`. v4.0 tidak memerlukan migration database baru.

Dokumen ini dibuat untuk kondisi proyek lokal Ubuntu yang masih memakai source dasar, sedangkan source Windows sudah berkembang melalui v1, v2, v2.1, v2.2, v2.2.3, dan v3.0.

## Isi paket

Paket ini menggunakan source final `v3/MINI_POS_v3.0` dari arsip pengembangan. Dokumen ini menjelaskan struktur paket historis v3.0 yang dahulu menggunakan `VERSION` `3.0.0`. Arsip saat ini adalah rilis v4.3.0 dengan perubahan Web GUI; business logic dan skema databasenya tetap berbasis v3.0.

Tambahan khusus Ubuntu di paket final:

- `bin/install-ubuntu-source.sh`: mengganti source lama dengan source final, membuat backup source, dan mempertahankan `.git`, `config/database.conf`, serta sesi.
- `bin/upgrade-db-v3.sh`: memeriksa struktur database dan hanya menerapkan migrasi yang belum ada, dengan backup sebelum perubahan.
- Panduan ini menjelaskan jalur upgrade dari database lama sampai skema v2 yang dibutuhkan aplikasi v3.0.

## Penting: source v3.0 dan skema database

v3.0 sendiri tidak menambah tabel/kolom. Namun, v3.0 menggunakan fitur yang diperkenalkan bertahap sebelum v3.0:

1. Migrasi v1: HPP/costing dan `operating_expenses` (`20261202_add_costing_and_operating_expenses.sql`).
2. Migrasi v2: batch FEFO, pajak/PPN, dan promosi (`20261217_add_batches_tax_promotions.sql`).
3. v2.1, v2.2, v2.2.3, dan v3.0: perubahan source/bug-fix/presentasi; tidak ada migrasi database tambahan di rilis-rilis tersebut.

`database/schema.sql` adalah skema lengkap untuk instalasi database BARU. Jangan import file itu ke database lama yang sudah berisi data.

## A. Siapkan ZIP di Ubuntu

Unduh/pindahkan `MINI_POS_v3.0_UBUNTU_FINAL.zip` ke Ubuntu. Contoh jika file berada di `~/Downloads`:

```bash
mkdir -p /tmp/mini-pos-v3-final
unzip ~/Downloads/MINI_POS_v3.0_UBUNTU_FINAL.zip -d /tmp/mini-pos-v3-final
```

Pastikan folder hasil ekstrak memiliki `VERSION` dan nilainya `3.0.0`:

```bash
cat /tmp/mini-pos-v3-final/MINI_POS_v3.0_UBUNTU_FINAL/VERSION
```

## B. Ganti source Ubuntu tanpa menghilangkan konfigurasi

Jalankan installer dari folder ekstrak. Sesuaikan path target bila folder proyekmu berbeda:

```bash
bash /tmp/mini-pos-v3-final/MINI_POS_v3.0_UBUNTU_FINAL/bin/install-ubuntu-source.sh \
  /home/haliq/SistemKasir-Point-of-Sale
```

Installer akan:

- membuat backup source lama di `~/mini-pos-backups/`;
- memperbarui seluruh file source menjadi v3.0;
- mempertahankan `.git` lokal;
- mempertahankan `config/database.conf` yang sudah berisi kredensial MariaDB;
- mempertahankan isi `storage/sessions/`;
- memperbaiki executable bit untuk entry point Bash/CGI.

Jangan ekstrak ZIP langsung menimpa folder lama tanpa menghapus file usang. Gunakan installer ini supaya file lama yang tidak lagi menjadi bagian v3.0 dibersihkan dengan terkontrol.

## C. Periksa migrasi database sebelum menerapkan

```bash
cd /home/haliq/SistemKasir-Point-of-Sale
bash bin/upgrade-db-v3.sh --check
```

Helper mengakses MariaDB lokal sebagai administrator melalui Unix Socket dengan SSL dinonaktifkan hanya untuk koneksi socket lokal, sesuai konfigurasi troubleshooting MariaDB Ubuntu pada mesin pengembangan ini. Koneksi aplikasi sehari-hari tetap memakai `config/database.conf` dan akun `mini_pos_app`.

Hasil deteksi yang mungkin:

- `costing v1 0/6` dan `batch v2 0/21`: kedua migrasi belum ada; helper akan menerapkan v1 lalu v2.
- `costing v1 6/6` dan `batch v2 0/21`: v1 sudah terpasang; helper hanya menerapkan v2.
- `costing v1 6/6` dan `batch v2 21/21`: database sudah lengkap; tidak ada perubahan.
- Jumlah di antara nol dan lengkap: helper berhenti karena mendeteksi migrasi parsial. Jangan menjalankan ulang file SQL secara manual sebelum kondisi diperiksa.

## D. Terapkan migrasi yang belum ada

Setelah hasil `--check` masuk akal, jalankan:

```bash
bash bin/upgrade-db-v3.sh --apply
```

Helper akan meminta otorisasi `sudo`, membuat backup database di `~/mini-pos-backups/`, kemudian menjalankan migrasi yang benar-benar belum ada. Migrasi v1 dan v2 bersifat berurutan. Jika ada error, helper berhenti; jangan jalankan ulang migrasi secara membabi buta. Periksa status kolom/tabel terlebih dahulu.

## E. Rekonsiliasi stok lama

Migrasi tidak menebak modal atau tanggal kedaluwarsa stok yang sudah ada. Setelah v2 diterapkan:

1. Jalankan `bash bin/pos.sh`.
2. Masuk sebagai Admin yang sudah ada. User lama tidak dihapus atau direset.
3. Buka **Pengelolaan Stok → Valuasi saldo stok lama**.
4. Untuk setiap produk dengan stok lama positif yang belum mempunyai batch, masukkan modal per unit dan tanggal kedaluwarsa hanya berdasarkan catatan yang bisa dipertanggungjawabkan.
5. Proses ini membuat batch pembuka dengan kuantitas yang sama dengan stok yang sudah ada; tidak menambahkan stok lagi.

Jangan menjual/mengeluarkan stok lama yang belum direkonsiliasi. Jangan mengarang nilai modal atau expiry.

## F. Tes source dan CLI

```bash
bash tests/smoke.sh
bash bin/pos.sh
```

Tes otomatis pada paket memakai mock/isolasi; tetap lakukan uji manual pada database pengujian sebelum transaksi sungguhan: barang, stok masuk, FEFO, expired, OUT, adjustment, promo, PPN, checkout, riwayat, dan laporan.

## G. Hak akses aplikasi

Tes identitas koneksi aplikasi:

```bash
mariadb --defaults-extra-file="$PWD/config/database.conf" \
  -e "SELECT DATABASE(), CURRENT_USER(), VERSION(); SHOW GRANTS;"
```

Akun aplikasi perlu `SELECT`, `INSERT`, `UPDATE`, dan `CREATE TEMPORARY TABLES` pada `mini_pos.*`. Berikan GRANT kepada host akun yang benar-benar ditampilkan oleh `CURRENT_USER()`; `mini_pos_app@localhost` berbeda dari `mini_pos_app@127.0.0.1`.

## H. Apache Web GUI (opsional)

Paket tetap menyertakan konfigurasi contoh Apache pada `deploy/apache/mini-pos.conf.example`, yang menggunakan deployment path `/var/www/mini-pos` agar source/config tidak dipublikasikan dari home directory. Ikuti bagian Ubuntu di `README.md`. Salin `config/database.conf` ke deployment dengan kepemilikan dan izin yang membolehkan `www-data` membacanya; jangan membuat file tersebut dapat dibaca publik.

## Yang tidak boleh dilakukan

- Jangan import `database/schema.sql` ke database lama berisi data.
- Jangan menjalankan `database/seed.sql` kecuali memang ingin menambahkan barang contoh.
- Jangan menjalankan migrasi v1 atau v2 dua kali.
- Jangan menghapus database, tabel, user Admin, transaksi, atau stok untuk mengatasi error migrasi.
- Jangan memasukkan `config/database.conf` ke GitHub atau membagikan isinya.
