# CLI Checkout Payment Flow — v6.2.0

## Alur kasir

1. Checkout hanya menampilkan barang aktif dengan stok tersedia (`stock > 0`). Produk stok 0 diinformasikan sebagai jumlah tersembunyi dan tidak dimasukkan ke daftar yang dapat dipilih.
2. Kasir memasukkan setiap ID barang satu kali beserta kuantitas. ID yang sama tidak boleh diinput dua kali; gabungkan kuantitas pada satu baris.
3. Backend menghitung harga, promo, PPN, kesiapan stok, dan HPP. CLI menampilkan rincian keranjang dan total bayar.
4. Kasir mendapat maksimal tiga percobaan input uang diterima. Input harus berupa angka Rupiah bulat tanpa titik atau koma.
5. Jika pembayaran kurang, CLI menunjukkan selisih dalam Rupiah dan meminta nominal baru. Input tidak valid juga menggunakan satu percobaan.
6. Tekan Enter pada prompt pembayaran yang kosong untuk membatalkan checkout.
7. Jika pembayaran cukup atau lebih, CLI memanggil `transaction_create` satu kali. Uang lebih diproses sebagai kembalian normal.
8. Jika total otoritatif berubah setelah kasir memasukkan uang (misalnya perubahan harga, promo, atau PPN), backend mengembalikan status `5` khusus pembayaran kurang. CLI meminta quote terbaru dan meminta ulang pembayaran dengan sisa percobaan.
9. Jika tiga percobaan tidak mencukupi, checkout dibatalkan. Tidak ada invoice baru dan proses checkout tidak mengurangi stok. CLI kembali ke menu Transaksi.

## Kode status `transaction_create`

- `0`: transaksi terkonfirmasi berhasil.
- `1`: input pengguna/keranjang tidak valid.
- `2`: kegagalan database atau proses internal.
- `3`: keranjang tidak siap, stok/batch/HPP/barang tidak memenuhi syarat.
- `4`: status checkout tidak dapat diverifikasi; jangan ulangi pembayaran sebelum memeriksa riwayat transaksi.
- `5`: pembayaran kurang; dapat diminta ulang oleh CLI.

Status `5` dipisahkan dari status `3` agar kekurangan pembayaran tidak disalahartikan sebagai masalah stok atau HPP. Handler API memetakan status tersebut menjadi HTTP 422 dengan pesan pembayaran yang spesifik.

## Database

Tidak ada perubahan schema, data, atau migration pada v6.2.0.
