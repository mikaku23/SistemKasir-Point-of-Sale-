# Validasi Jumlah dan Stok pada Checkout CLI — v6.4.0

Saat kasir memilih ID barang, CLI meminta snapshot barang aktif terbaru. Stok pada snapshot tersebut menjadi batas jumlah pada prompt berikutnya.

Contoh bila stok tersedia 20 unit tetapi kasir memasukkan 23:

```text
ID barang: 1
Jumlah: 23
Stok tidak cukup. Tersedia 20 unit. Percobaan gagal 1/3.
Masukkan jumlah maksimal 20 unit.
Jumlah: 20
```

Jumlah baru diterima jika berupa bilangan bulat positif dan tidak melebihi stok yang tersedia. Kesalahan input juga menggunakan batas tiga percobaan. Jika tiga percobaan gagal, checkout saat itu dibatalkan seluruhnya; item sebelumnya dalam keranjang tidak akan diteruskan menjadi transaksi. Enter kosong pada prompt jumlah juga membatalkan checkout.

Pemeriksaan input membantu kasir memperbaiki jumlah lebih awal, tetapi bukan pengganti validasi backend. Kalkulasi keranjang dan proses checkout tetap memeriksa ketersediaan batch, HPP, serta stok aktual secara otoritatif. Karena itu, jika stok berubah setelah input jumlah diterima, backend tetap dapat menolak checkout dengan aman.

Tidak ada perubahan database atau migration pada v6.4.0.
