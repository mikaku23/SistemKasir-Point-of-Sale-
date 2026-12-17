# MINI POS v2.2 — Laporan Keuangan dan Keuntungan per Batch

> Catatan: tampilan ringkasan dan definisi kesimpulan yang berlaku pada rilis terbaru dijelaskan di [`FINANCIAL_REPORT_V3_0.md`](FINANCIAL_REPORT_V3_0.md). Dokumen ini dipertahankan sebagai dasar aturan batch v2.2.

## 1. Prinsip sumber data

Harga jual, diskon, PPN, pembayaran, HPP, dan alokasi FEFO disimpan sebagai snapshot saat transaksi terjadi. Laporan historis tidak menghitung ulang transaksi menggunakan harga produk atau promo yang berlaku sekarang. Setiap barang yang terjual ditelusuri kembali ke `inventory_batches` melalui `stock_movement_batch_details`.

## 2. Rumus penjualan

- Penjualan sebelum promo = jumlah (harga asli snapshot × kuantitas).
- Potongan promo = jumlah potongan yang benar-benar diterapkan pada item.
- Penjualan bersih / omzet = penjualan sebelum promo − potongan promo. Nilai ini belum termasuk PPN.
- PPN dipungut = jumlah PPN transaksi. PPN bukan pendapatan toko.
- Total tagihan = penjualan bersih + PPN.
- Uang kembalian = uang diterima − total tagihan.

## 3. HPP dan laba penjualan

HPP transaksi adalah jumlah biaya aktual dari batch yang dialokasikan FEFO. Untuk setiap batch: `HPP batch terjual = jumlah (kuantitas batch yang dialokasikan × modal per unit batch)`. Nilai tersebut disimpan sebagai snapshot biaya item dan pergerakan `SALE`, bukan dihitung ulang dari rata-rata stok saat laporan dibuka.

`Laba kotor penjualan = penjualan bersih − HPP barang terjual`.

## 4. Keuntungan per batch

Setiap baris batch menampilkan jumlah awal, modal/unit, modal awal, unit yang terjual, nilai sebelum promo, diskon promo, penjualan bersih, HPP aktual, laba kotor, pengeluaran non-penjualan, jumlah tersisa dan nilai modal tersisa.

`Laba kotor batch = penjualan bersih dari batch − HPP aktual batch yang terjual`.

Penjualan bersih batch memakai `transaction_details.unit_price` snapshot (harga akhir ketika transaksi) × kuantitas alokasi dari batch tersebut. HPP batch memakai `stock_movement_batch_details.cost_total`. Jika satu produk memiliki beberapa batch, FEFO mengalokasikan batch yang tanggal expired-nya paling dekat terlebih dahulu.

Laporan menghitung total penjualan bersih, HPP dan laba dari seluruh alokasi batch, lalu membandingkannya dengan snapshot transaksi. Ketiganya harus cocok: penjualan batch = omzet bersih, HPP batch = HPP laporan, serta laba batch = laba kotor laporan. Jika jumlah tidak sama atau ada alokasi/biaya yang hilang, laporan menandai rekonsiliasi `BELUM LENGKAP`; angka yang belum dapat dibuktikan tidak boleh dianggap nol.

## 5. Persediaan dan pengeluaran non-penjualan

- Modal pembelian batch = jumlah modal pada pergerakan stok IN selama periode.
- Nilai persediaan saat ini = jumlah (sisa kuantitas batch yang belum kedaluwarsa × modal batch/unit). Ini adalah aset stok yang belum terjual, bukan beban dan tidak langsung dikurangkan dari laba.
- OUT manual, stok expired dan koreksi stok turun ditampilkan terpisah sebagai nilai modal barang yang keluar di luar penjualan. Aplikasi mengurangkannya pada `Hasil Operasional` berdasarkan asumsi bahwa OUT manual adalah pemakaian/pengeluaran persediaan non-penjualan. Jika kasusnya perpindahan antarlokasi, jangan catat sebagai OUT kerugian; diperlukan jenis mutasi transfer tersendiri agar tidak salah klasifikasi.
- Beban operasional diambil dari `operating_expenses` yang tidak dibatalkan.
- Hasil Operasional = laba kotor penjualan − OUT manual − nilai stok expired − koreksi stok turun − beban operasional.

## 6. Format Rupiah

CLI dan Web memakai pemisah ribuan Indonesia: `Rp20.000`, `Rp1.250.000`, dan nilai pecahan (bila memang ada) seperti `Rp25.421,50`. Nilai bulat tidak ditampilkan dengan akhiran `,00`.

## 7. Pembatasan periode

Aktivitas batch, penjualan, biaya dan mutasi dihitung dari tanggal transaksi/pergerakan di rentang yang dipilih. `Nilai Persediaan Saat Ini` adalah saldo ketika laporan dibuka, bukan rekonstruksi nilai stok pada akhir tanggal laporan.
