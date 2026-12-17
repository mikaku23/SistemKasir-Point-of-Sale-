# MINI POS v3.0 — Petunjuk Pembaruan Final Ubuntu

Paket ini adalah source final v3.0 yang disusun dari rilis Windows sampai `v3/MINI_POS_v3.0` di arsip pengembangan. v3.0 memuat seluruh perubahan source sebelumnya, termasuk perbaikan v2.1, v2.2, v2.2.3, dan ringkasan laporan keuangan v3.0.

## Untuk proyek Ubuntu yang masih memakai source awal

1. Ekstrak ZIP final ke folder sementara.
2. Jalankan `bin/install-ubuntu-source.sh /home/haliq/SistemKasir-Point-of-Sale` dari folder ekstrak. Installer membuat backup source serta mempertahankan `.git`, `config/database.conf`, dan sesi.
3. Masuk ke folder proyek dan periksa skema:

   ```bash
   cd /home/haliq/SistemKasir-Point-of-Sale
   bash bin/upgrade-db-v3.sh --check
   ```

4. Jika hasil pemeriksaan menunjukkan migrasi yang belum diterapkan, jalankan:

   ```bash
   bash bin/upgrade-db-v3.sh --apply
   ```

   Helper membuat backup database dan hanya menerapkan tahap yang belum ada. Jika mendeteksi skema parsial, helper berhenti; jangan menjalankan file migration secara berulang.

5. Jalankan test dan CLI:

   ```bash
   bash tests/smoke.sh
   bash bin/pos.sh
   ```

6. Untuk konfigurasi Apache CGI, ikuti `docs/UBUNTU_UPGRADE_FROM_BASE_TO_V3.md` dan bagian Ubuntu pada `README.md`.

## Urutan database

- v1: `20261202_add_costing_and_operating_expenses.sql`.
- v2: `20261217_add_batches_tax_promotions.sql`.
- v2.1, v2.2, v2.2.3, dan v3.0: tidak menambah migrasi database.

`database/schema.sql` adalah schema lengkap untuk database baru saja. Jangan import ulang ke database lama yang sudah memiliki data. `database/seed.sql` hanya data contoh opsional.

## Apa yang berubah pada v3.0

- Laporan Web menampilkan ringkasan dan kesimpulan terlebih dahulu.
- Tombol **Lihat Detail Laporan** membuka rincian batch, FEFO, produk, promo, PPN, grafik, dan rekonsiliasi.
- CLI menampilkan kesimpulan lalu bertanya apakah detail ingin dilihat.
- Metrik modal semua batch dan modal batch pada periode ditampilkan terpisah.
- Rumus laba menggunakan HPP batch yang benar-benar terjual. Modal batch untuk barang yang belum terjual tetap menjadi nilai persediaan, bukan beban periode.

## Catatan keamanan

`config/database.conf` tidak disertakan di ZIP. Installer mempertahankan file lokal yang sudah ada. Jangan mengunggah file konfigurasi yang berisi password ke GitHub.
