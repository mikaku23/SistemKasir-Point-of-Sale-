# MINI POS v5.0 — Supplier Management

## Fitur
- Master supplier tersedia pada Web GUI di antara Manajemen Barang dan Pengelolaan Stok.
- CLI menyediakan menu Kelola Supplier di dalam menu Pengelolaan Stok.
- Supplier mendukung tambah, daftar/cari, detail, edit, nonaktifkan, dan aktifkan kembali.
- Hapus supplier adalah soft-delete (nonaktifkan), bukan penghapusan fisik, agar riwayat penerimaan dan audit batch tidak terputus.
- Setiap stok masuk (IN) wajib memilih supplier aktif. CLI menampilkan daftar supplier lebih dahulu, kemudian meminta ID secara terpisah.
- Supplier tersimpan pada `inventory_batches.supplier_id`; riwayat pergerakan stok menampilkan supplier penerimaan.
- Batch lama dan batch valuasi saldo awal tetap memiliki `supplier_id = NULL`; data historis tidak ditebak.

## Database
- Fresh install: `database/schema.sql` sudah mencakup tabel `suppliers` dan relasi `inventory_batches.supplier_id`.
- Existing v4.x: jalankan `bash bin/upgrade-db-v5.sh --check`, lalu `bash bin/upgrade-db-v5.sh --apply`.
- Helper membuat backup dan menerapkan hanya komponen yang belum ada.
- Tidak perlu menjalankan ulang `schema.sql`, `seed.sql`, atau migrasi v1/v2.

## Aturan data
- `supplier_code` harus unik; nama dan kode wajib diisi.
- Supplier nonaktif tidak dapat dipilih pada penerimaan stok baru.
- Supplier yang sudah direferensikan batch tidak dihapus permanen.
- `ADJUSTMENT` dan valuasi saldo pembuka boleh tidak memiliki supplier.
