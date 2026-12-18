# CLI Checkout Payment Flow — v6.3.0

## Alur kasir

1. Checkout menampilkan barang aktif dengan stok tersedia (`stock > 0`).
2. Kasir mengisi keranjang; backend menghitung harga, promo, PPN, stok, dan HPP.
3. Setelah `TOTAL DIBAYAR`, CLI langsung meminta `Uang diterima (Rupiah):` tanpa heading pembayaran atau penjelasan tambahan.
4. Jika nominal cukup atau lebih, transaksi diproses. Uang lebih menjadi kembalian seperti biasa.
5. Jika nominal kurang, tampil satu peringatan ringkas yang sekaligus menunjukkan percobaan gagal, misalnya `Pembayaran kurang Rp5.000. Percobaan gagal 1/3.` Lalu prompt input tampil kembali.
6. Input tidak valid menghabiskan satu percobaan dan menampilkan peringatan singkat beserta penghitung gagal.
7. Setelah kegagalan ketiga, transaksi dibatalkan. Tidak ada invoice baru dan checkout tidak mengurangi stok.
8. Enter kosong pada prompt pembayaran membatalkan checkout.
9. Jika total berubah saat verifikasi server, CLI menampilkan total terbaru dan kekurangan pembayaran dalam satu peringatan, lalu meminta nominal kembali selama masih ada percobaan.

## Database

Tidak ada perubahan schema, data, atau migration pada v6.3.0.
