# MINI POS v6.4.0 — Validasi jumlah terhadap stok pada saat input

## Perubahan utama

- Setelah kasir memasukkan ID barang, CLI memuat ulang stok terkini sebelum meminta jumlah.
- Jumlah yang melebihi stok langsung ditolak pada prompt jumlah; jumlah tersebut tidak dimasukkan ke keranjang.
- Peringatan menampilkan stok tersedia dan percobaan gagal, maksimal tiga kali untuk setiap barang.
- Input jumlah tidak valid atau nol juga memakai batas tiga percobaan.
- Jika tiga percobaan jumlah gagal, seluruh transaksi dibatalkan sebelum kalkulasi keranjang/pembayaran; tidak ada invoice dan tidak ada stok yang dikurangi.
- Menekan Enter pada input jumlah membatalkan transaksi dengan aman.
- Pemeriksaan stok di tahap input melengkapi, bukan menggantikan, validasi batch/HPP dan transaksi atomik pada backend. Jika stok berubah setelah pengecekan, proses checkout tetap diverifikasi kembali oleh backend.
- Mempertahankan penyederhanaan prompt pembayaran v6.3: setelah total langsung meminta uang diterima dan hanya menampilkan peringatan bila pembayaran kurang/tidak valid.

## Database

Tidak ada perubahan struktur, data, indeks, atau migrasi database pada v6.4.0. Database v6.0/v6.1 yang telah digunakan tetap dipakai tanpa reset atau import ulang.

## Pengujian

`tests/cli_transaction_quantity_stock_retry.sh` menguji jumlah melebihi stok, percobaan gagal tiga kali, stok yang berubah setelah daftar ditampilkan, dan pembatalan pada prompt jumlah. `tests/cli_transaction_payment_retry.sh` menguji ulang alur pembayaran tiga percobaan dan prompt pembayaran ringkas.
