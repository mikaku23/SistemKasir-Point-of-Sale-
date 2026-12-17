# MINI POS v6.0.0 — Kode Otomatis

## Perubahan

- Kode barang dibuat sebagai `BRG-YY-NNN` berdasarkan tahun dan ID barang.
- Kode supplier dibuat sebagai `SUP-YY-NNN` berdasarkan tahun dan ID supplier.
- Invoice dibuat sebagai `INV-YYMMDD-NNNN-RRR` berdasarkan tanggal, ID transaksi, dan tiga digit acak.
- Batch dibuat sebagai `BATCH-NNNN-PPP-SSS-YYMMDD` berdasarkan ID batch, tiga digit akhir ID barang/supplier, dan tanggal penerimaan.
- Kolom kode menjadi kode sistem; CLI/Web tidak meminta kode secara manual.
- Kode tampil di daftar, detail, riwayat stok, alokasi FEFO, laporan, dan pusat petunjuk.
- Riwayat pergerakan stok menampilkan modal/unit dan total modal dalam format Rupiah.
- Migrasi `bin/upgrade-db-v6.sh` menormalkan database lama dengan backup dan tanpa reset.

## Kompatibilitas dan batas

- Primary key numerik tetap menjadi referensi relasional internal.
- Batch lama tanpa supplier menggunakan segmen supplier `000`; sistem tidak menebak supplier historis.
- Suffix invoice historis dibuat deterministik saat backfill; invoice baru memakai suffix acak.
- Tidak mengubah rumus FEFO, HPP, pajak, promosi, atau pemisahan pembelian persediaan dari beban laba-rugi.
