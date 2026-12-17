# Upgrade database MINI POS ke v2

## Tentukan jenis database terlebih dahulu

**Fresh install:** import `database/schema.sql` (dan `database/seed.sql` hanya bila memerlukan barang contoh). Jangan jalankan migration v2 sesudahnya.

**Database yang sudah berisi data v1:** backup/Export dari phpMyAdmin dahulu. Jangan drop database. Pastikan v1 sudah menerapkan migration costing/operating expenses tanggal 2 Desember 2026.

Periksa apakah komponen v2 sudah ada:

```sql
SELECT table_name FROM information_schema.tables
WHERE table_schema='mini_pos'
  AND table_name IN ('tax_settings','product_promotions','inventory_batches','stock_movement_batch_details');

SELECT table_name,column_name FROM information_schema.columns
WHERE table_schema='mini_pos' AND (
  (table_name='transactions' AND column_name IN ('subtotal','discount_total','tax_setting_id','tax_percent_snapshot','tax_amount'))
  OR (table_name='transaction_details' AND column_name IN ('original_unit_price','promo_id','promo_percent_snapshot','discount_subtotal'))
);
```

Jika seluruh tabel dan kolom tersebut sudah ada, database sudah memakai struktur v2—jangan jalankan migration lagi. Jika belum ada dan database memiliki skema v1/prasyarat costing, jalankan tepat satu kali:

```bash
mysql -u root -p mini_pos < database/migrations/20261217_add_batches_tax_promotions.sql
```

Migration v2 bukan migration idempotent untuk operasi `ALTER TABLE`; jangan menjalankannya dua kali. Jika ada error di tengah, hentikan dan periksa `information_schema` serta log SQL sebelum mencoba memperbaiki. Jangan menghapus tabel atau database untuk mengatasi error migration.

## Stok lama sesudah migration

Migration sengaja tidak menebak modal dan tanggal kedaluwarsa untuk stok lama. Jalankan `bash bin/pos.sh`, buka Pengelolaan Stok → **Valuasi saldo stok lama**, pilih barang dengan stok lama positif yang belum mempunyai batch, masukkan modal beli per unit dan masa berlaku yang diketahui, lalu beri catatan asal nilai. Proses ini membuat batch pembuka yang kuantitasnya sama dengan stok yang telah ada; jumlah stok tidak ditambah.

Jangan melakukan valuasi pada produk yang stoknya nol atau sudah mempunyai batch. Produk yang stoknya masih ada tanpa HPP tidak dapat dijual/keluar sampai direkonsiliasi.
