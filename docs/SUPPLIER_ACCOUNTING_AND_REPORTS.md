# Perlakuan Pembelian Supplier dan Pelaporan MINI POS

## 1. Penerimaan stok dari supplier

Setiap penerimaan stok (`IN`) baru wajib memilih supplier aktif. Batch menyimpan supplier, produk, jumlah diterima, biaya perolehan per unit, tanggal penerimaan, serta tanggal kedaluwarsa. Nilai perolehan batch dihitung sebagai:

`Nilai perolehan batch = quantity_received × unit_cost`

Nilai ini adalah nilai persediaan yang diterima. Nilai tersebut bukan otomatis beban laba-rugi saat penerimaan dilakukan.

## 2. Saat barang terjual

Penjualan mengonsumsi batch berdasarkan FEFO. Alokasi batch yang benar-benar digunakan disimpan pada `stock_movement_batch_details`. HPP penjualan berasal dari biaya batch yang digunakan:

`HPP terjual = Σ (quantity dari batch × unit_cost snapshot batch)`

Laba kotor tetap dihitung sebagai penjualan bersih setelah promo dikurangi HPP unit yang benar-benar terjual. Nilai batch yang masih tersisa tetap menjadi aset persediaan.

## 3. Hubungan supplier dan invoice penjualan

Satu invoice tidak selalu mempunyai satu supplier. Jika alokasi FEFO mengambil barang dari lebih dari satu batch, invoice itu dapat memiliki beberapa supplier asal. Oleh karena itu, MINI POS tidak menyimpan satu `supplier_id` langsung pada transaksi penjualan. Rincian supplier ditelusuri secara historis melalui relasi:

`transactions → stock_movements (SALE) → stock_movement_batch_details → inventory_batches → suppliers`

Rincian ini ditampilkan pada bagian **Asal supplier pada transaksi penjualan** saat detail laporan dibuka. Ia merupakan jejak asal batch/HPP, bukan pembelian baru.

## 4. Isi detail laporan

- **Penerimaan barang dari supplier:** batch yang diterima dari supplier dalam rentang tanggal yang dipilih, dengan jumlah dan nilai perolehan. Batch lama yang tidak memiliki `supplier_id` tidak dimasukkan ke daftar pembelian supplier.
- **Asal supplier pada transaksi penjualan:** invoice, supplier asal, barang/batch, kuantitas batch yang terjual, penjualan yang dialokasikan, HPP, dan laba kotor alokasi.
- **Keuntungan per batch:** menyertakan supplier yang terkait dengan batch.

## 5. Batasan modul

MINI POS v5.3 mencatat identitas supplier dan nilai perolehan persediaan. Modul ini belum mencatat apakah tagihan supplier sudah dibayar, belum dibayar, atau dibayar sebagian. Karena itu, nilai pembelian tidak boleh dianggap sebagai kas keluar aktual atau saldo utang supplier tanpa fitur pembayaran/hutang yang terpisah.

## 6. Database

Tidak ada migrasi baru pada v5.3. Fitur ini memakai relasi supplier dan batch yang sudah tersedia sejak v5.0. Database existing tidak perlu di-reset, dan file `schema.sql` / `seed.sql` tidak perlu diimpor ulang.
