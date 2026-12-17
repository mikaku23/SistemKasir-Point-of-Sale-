# MINI POS v5.3.2 — Perapian Detail Supplier pada CLI

## Perbaikan
- Bagian C laporan CLI (penerimaan dari supplier) diubah dari satu baris panjang menjadi blok per batch dengan label Supplier, tanggal, barang, kode, jumlah, harga/unit, nilai pembelian, kedaluwarsa, dan petugas.
- Bagian D laporan CLI (asal supplier pada penjualan) diubah menjadi blok per alokasi FEFO dengan invoice, waktu, supplier, batch, barang, kuantitas, harga jual, penjualan teralokasi, HPP, dan laba kotor.
- Nilai panjang dibungkus agar tetap terbaca pada terminal sekitar 80 kolom. Kolom label diratakan agar tampilan bersih dan mudah dipindai.
- Batch historis tanpa supplier tetap ditandai secara eksplisit sebagai supplier yang belum tercatat; sistem tidak menebak pemasoknya.
- Detail profil Supplier CLI tetap menggunakan bagian Profil, Ringkasan Penerimaan, dan Riwayat Penerimaan.

## Database dan business logic
Tidak ada perubahan schema, migrasi, API, atau perhitungan transaksi/HPP/FEFO. Perubahan hanya pada lapisan presentasi CLI dan tes regresinya. Tidak perlu menjalankan migrasi database.
