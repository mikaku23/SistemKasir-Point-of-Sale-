# MINI POS v2.2 — Perbaikan Status, Checkout, dan Laporan Batch

- `Lihat semua barang` CLI kini menggabungkan hasil filter active dan inactive, serta memberi status berdasarkan filter database; tidak menggunakan label yang dapat stale. Query produk mengirim flag 1/0 eksplisit.
- Checkout menyimpan snapshot HPP sebagai jumlah persis biaya alokasi batch, bukan hasil pembulatan rata-rata × jumlah.
- Setelah `COMMIT`, checkout memverifikasi invoice unik pada koneksi baru. Ini mencegah terminal melaporkan gagal ketika data transaksi sebenarnya sudah tersimpan dan menghindari kasir mencoba menagih ulang.
- Laporan memvalidasi alokasi batch untuk SALE, OUT, EXPIRED dan koreksi stok turun; biaya yang tidak lengkap tidak dianggap nol.
- Laporan menampilkan pembelian stok, margin, penjualan sebelum promo, diskon, omzet bersih, PPN, tagihan, HPP, laba kotor dan nilai persediaan saat ini secara terpisah.
- Detail batch menunjukkan nilai sebelum promo, diskon, penjualan bersih, HPP batch, laba kotor, pengeluaran non-penjualan dan nilai sisa.
- Riwayat transaksi dan struk Web menampilkan alokasi batch FEFO; CLI struk juga sudah menampilkan detail batch.
- Format Rupiah CLI dan Web menggunakan pemisah ribuan Indonesia (`Rp20.000`) dan menampilkan dua desimal hanya jika pecahan memang ada (`Rp25.421,50`). Karakter panah/multiplikasi pada keluaran CLI diganti dengan teks ASCII agar aman di Git Bash Windows.
- Web memakai formatter Rupiah bersama yang mempertahankan angka besar menggunakan BigInt ketika memformat, dan laporan menampilkan total penjualan/HPP/laba batch untuk direkonsiliasi dengan ringkasan periode.
- Fallback struk CLI memakai formatter Rupiah yang sama, sehingga format tidak berubah jika detail struk sementara gagal dimuat.

Tidak ada perubahan skema database pada v2.2. ZIP ini tetap memakai tabel batch/promo/PPN yang sudah dibuat pada migration v2.1.
