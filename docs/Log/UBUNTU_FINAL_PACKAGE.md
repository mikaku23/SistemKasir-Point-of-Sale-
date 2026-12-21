# MINI POS v6.4.0 Ubuntu Final

Paket ini mempertahankan arsitektur satu business logic Bash untuk CLI dan Web GUI. HTML, CSS, dan JavaScript hanya menangani antarmuka; proses bisnis tetap berada pada modul Bash bersama.

## v6.4.0 — Validasi jumlah dan stok

- Stok barang dimuat ulang setelah ID dipilih dan sebelum input jumlah.
- Jumlah melebihi stok langsung ditolak, dengan maksimal tiga percobaan per barang.
- Tiga kegagalan membatalkan seluruh checkout sebelum kalkulasi keranjang atau pembayaran.
- Input jumlah kosong membatalkan checkout.
- Validasi backend untuk stok, batch, dan HPP tetap aktif.
- Tidak ada perubahan database atau migrasi.

## v6.3.0 — Prompt pembayaran ringkas

- Setelah `TOTAL DIBAYAR`, CLI langsung menampilkan prompt `Uang diterima (Rupiah):`.
- Pesan percobaan hanya muncul jika nominal tidak valid atau pembayaran kurang.

## v6.2.0 — Dasar alur pembayaran CLI

- Kasir mendapat maksimal tiga percobaan saat uang diterima kurang.
- Selisih pembayaran ditampilkan dalam format Rupiah.
- Jika ketiga percobaan tetap kurang, checkout dibatalkan; tidak ada invoice dan stok tidak dikurangi.
- Enter kosong membatalkan pembayaran.
- Total yang berubah saat checkout dimuat ulang dari backend sebelum kasir diminta memasukkan nominal baru.
- Daftar transaksi hanya menampilkan barang aktif yang memiliki stok tersedia.
- Tidak ada perubahan skema atau migrasi database.

## Perubahan v5.3.2 — Perapian detail supplier CLI

- Detail profil supplier CLI tetap dikelompokkan menjadi Profil, Ringkasan Penerimaan, dan Riwayat Penerimaan; bagian supplier pada laporan kini dicetak sebagai blok penerimaan dan blok alokasi FEFO yang berlabel.
- Parser laporan tetap menggunakan placeholder untuk kode supplier kosong pada batch historis, mencegah field bergeser.
- Bagian C laporan CLI menampilkan satu blok per penerimaan dengan supplier, tanggal, barang, jumlah, harga beli/unit, nilai pembelian, kedaluwarsa, dan petugas.
- Bagian D laporan CLI menampilkan satu blok per alokasi FEFO dengan invoice, supplier asal, batch, barang, kuantitas, harga jual, penjualan teralokasi, HPP, dan laba.
- Label diratakan dan nilai panjang dibungkus agar mudah dibaca pada terminal sekitar 80 kolom.
- Batch historis tanpa supplier tetap dilabeli secara eksplisit; asal supplier tidak direka.
- Tidak ada migrasi database baru. Perubahan v5.3.2 hanya pada format output CLI.

## v6.1

Aturan tampilan ID/kode kosong menggunakan `0`, bukan `-`/`—`. Petunjuk GUI memuat arti seluruh segmen BRG, SUP, INV, dan BATCH. Tidak ada migrasi database baru.

## Database

Tidak ada migrasi baru pada v5.3.2. Perubahan memakai tabel `suppliers` dan relasi `inventory_batches.supplier_id` yang telah ditambahkan pada v5.0. Untuk database yang sudah lengkap pada v5.0 atau v5.2, **tidak perlu** menjalankan `upgrade-db-v5.sh --apply`, `schema.sql`, atau `seed.sql` lagi.

Untuk database lama yang belum pernah mendapat fitur Supplier, gunakan `bash bin/upgrade-db-v5.sh --check`, lalu `--apply` hanya bila komponen Supplier belum lengkap. Helper membuat backup sebelum migrasi.

## Pemasangan source dan deployment Web GUI

1. Ekstrak ZIP ke folder sementara.
2. Jalankan `bash bin/install-ubuntu-source.sh /home/USER/SistemKasir-Point-of-Sale` dari folder hasil ekstraksi. Installer mempertahankan `config/database.conf`, `.git`, dan sesi lokal.
3. Jalankan `bash tests/smoke.sh`.
4. Jalankan `bash bin/deploy-web-ubuntu.sh /var/www/mini-pos` untuk memperbarui deployment Apache.
5. Buka ulang GUI dan lakukan hard refresh browser.

Lihat `CHANGELOG_V5.3.2.md`, `docs/SUPPLIER_ACCOUNTING_AND_REPORTS.md`, `CHANGELOG_V5.3.0.md`, `docs/UBUNTU_INSTALL_V5.0.md`, dan `docs/ARCHITECTURE.md`.


## v6.1.0 — Standardisasi kode otomatis

Jalankan `bash bin/upgrade-db-v6.sh --check`. Jika database belum memenuhi format kode otomatis, jalankan `bash bin/upgrade-db-v6.sh --apply`; helper membuat backup sebelum mengubah data kode dan kolom baru. Jangan impor ulang schema/seed pada database berisi data. Panduan lengkap ada di `docs/UBUNTU_UPGRADE_V6.md`.


## Instalasi dan migrasi v6.0

1. Pasang source dengan `bin/install-ubuntu-source.sh` (mempertahankan `.git`, `config/database.conf`, dan sesi).
2. Jalankan `bash tests/smoke.sh`.
3. Periksa format kode melalui `bash bin/upgrade-db-v6.sh --check`.
4. Jalankan `bash bin/upgrade-db-v6.sh --apply` hanya jika pemeriksaan menyatakan perlu. Helper membuat backup lebih dahulu dan tidak melakukan reset database.
5. Deploy GUI dengan `bash bin/deploy-web-ubuntu.sh /var/www/mini-pos`.

Format kode dijelaskan pada `docs/CODE_FORMATS_V6.md`; panduan database ada di `docs/UBUNTU_UPGRADE_V6.md`.
