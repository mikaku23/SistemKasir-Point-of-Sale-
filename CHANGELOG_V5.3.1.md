# MINI POS v5.3.1 — CLI Supplier and Report Parsing Fix

## Perbaikan
- Detail supplier CLI disusun menjadi bagian Profil, Ringkasan Penerimaan, dan Riwayat Penerimaan Terbaru.
- Nilai pembelian dan modal per unit diformat menggunakan formatter Rupiah bersama.
- Riwayat batch detail supplier menampilkan kuantitas, tanggal masuk, tanggal kedaluwarsa, modal/unit, dan nilai batch secara terpisah.
- Kode supplier kosong pada batch historis, penerimaan, dan alokasi FEFO diberi placeholder sebelum `@tsv`. Ini mencegah Bash `read` dengan `IFS=$'\t'` menggabungkan field kosong dan menggeser seluruh kolom berikutnya.
- Menambahkan regresi untuk batch historis tanpa supplier agar kuantitas, tanggal, harga beli, penjualan, HPP, dan laba tercetak pada field yang benar.

## Database
Tidak ada perubahan schema atau migrasi. Database v5.0/v5.3 tetap digunakan.
