# Patch MINI POS v6.4

v6.4.0 tidak mengubah skema atau data database; tidak perlu menjalankan migrasi.

## v6.4 — Validasi jumlah dan stok pada checkout CLI

- Stok aktual dimuat ulang saat ID barang dipilih.
- Jumlah melebihi stok ditolak langsung pada prompt jumlah.
- Input jumlah tidak valid, nol, atau melebihi stok mendapat maksimal tiga percobaan.
- Tiga kegagalan membatalkan seluruh checkout sebelum perhitungan keranjang/pembayaran; stok tidak berubah.
- Enter kosong membatalkan checkout dengan aman.
- Validasi backend untuk stok, batch, dan HPP tetap aktif.

## v6.3 — Penyederhanaan prompt pembayaran CLI

- Setelah total dibayar, CLI langsung meminta uang diterima.
- Informasi percobaan hanya muncul ketika nominal tidak valid atau pembayaran kurang.
- Maksimal tiga percobaan dan pembatalan aman tetap berlaku.

Rilis v6.1 menyeragamkan tampilan nilai kode/ID yang tidak tersedia menjadi 0, serta memperjelas petunjuk format kode otomatis Barang, Supplier, Invoice, dan Batch. Kode dihasilkan oleh business logic Bash setelah ID database tersedia; kode tidak diminta dari CLI maupun Web GUI. Aturan rinci tersedia di `docs/CODE_FORMATS_V6.md`.


## v6.2 — Checkout CLI (dasar)

- Pembayaran kurang diberi hingga tiga percobaan input ulang.
- Setelah tiga percobaan kurang, checkout dibatalkan tanpa menyimpan transaksi atau mengurangi stok.
- Enter kosong membatalkan checkout dengan aman.
- Jika total otoritatif berubah saat checkout (misalnya perubahan PPN/promo/harga), server mengembalikan status khusus agar CLI memuat ulang total dan meminta nominal baru.
- Daftar barang di kasir hanya menampilkan barang aktif dengan stok tersedia.
- Database tidak berubah; tidak ada migration.

## Perubahan kode

- Barang: `BRG-YY-NNN` (tahun dibuat + ID minimum tiga digit).
- Supplier: `SUP-YY-NNN` (tahun dibuat + ID minimum tiga digit).
- Invoice: `INV-YYMMDD-NNNN-RRR` (tanggal, ID minimum empat digit, suffix tiga digit).
- Batch: `BATCH-NNNN-PPP-SSS-YYMMDD` (ID batch, tiga digit akhir ID barang/supplier, tanggal masuk; `SSS=000` tanpa supplier).
- CLI riwayat pergerakan menampilkan modal/unit dan total modal dalam format Rupiah, bersama kode batch/supplier.
- Update data barang/supplier tidak mengganti kode otomatis.
- Database helper backfill mempertahankan data lama dan membuat backup.

## Upgrade Ubuntu

```bash
bash bin/install-ubuntu-source.sh /home/haliq/SistemKasir-Point-of-Sale
cd /home/haliq/SistemKasir-Point-of-Sale
bash tests/smoke.sh
```

Lalu deploy Web GUI bila digunakan:

```bash
bash bin/deploy-web-ubuntu.sh /var/www/mini-pos
sudo systemctl restart apache2
```

**Tidak ada langkah migrasi database untuk v6.4.0.** Jangan menjalankan upgrade, reset, impor ulang `schema.sql`, atau `seed.sql` hanya untuk memasang versi ini. Jika database lama belum pernah menyelesaikan upgrade format kode v6.0, periksa dulu melalui panduan historis `docs/UBUNTU_UPGRADE_V6.md`; lakukan migrasi hanya jika pemeriksaan menyatakan memang diperlukan.

