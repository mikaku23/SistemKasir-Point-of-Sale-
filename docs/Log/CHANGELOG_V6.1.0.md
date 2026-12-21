# MINI POS v6.1.0 — Aturan Tampilan Kode Kosong dan Petunjuk Kode

## Perubahan
- Seluruh tampilan kode/ID opsional menggunakan `0` saat data tidak tersedia, bukan `-` atau `—`.
- Label berpasangan tidak lagi menghasilkan kode menggantung, misalnya `BRG-26-003 — 0` jika nama barang tidak tersedia.
- Konsistensi diterapkan pada CLI dan Web GUI: Barang, Supplier, Batch, Invoice, ID referensi, dan riwayat.
- Nilai supplier yang tidak tercatat pada batch historis ditampilkan dengan kode `0` dan penjelasan historis. Segmen `SSS=000` pada kode batch tetap berarti batch tanpa supplier.
- Pusat Petunjuk menjelaskan prefix, setiap segmen angka, aturan padding, suffix acak invoice, arti `000`, dan konvensi `0`.
- HPP/biaya yang belum diketahui tetap ditampilkan sebagai belum lengkap, bukan Rp0 agar tidak mengubah makna akuntansi.
- Asset cache-buster dinaikkan ke `6.1.0`.

## Database
Tidak ada perubahan schema, migration, atau data. Database v6.0 yang telah diverifikasi tetap digunakan.
