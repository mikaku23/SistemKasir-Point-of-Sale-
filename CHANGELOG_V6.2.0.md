# MINI POS v6.2.0 — Checkout CLI dengan percobaan pembayaran

## Masalah yang diperbaiki

Sebelumnya, apabila uang diterima lebih kecil daripada total, `transaction_create` langsung mengembalikan error. CLI kemudian keluar dari proses checkout, sehingga kasir harus mengulang alur transaksi dari awal meskipun keranjang sudah benar.

## Perilaku baru

1. Setelah keranjang siap dan total dihitung, CLI meminta uang diterima dengan penghitung percobaan 1/3.
2. Jika nominal kurang, CLI menampilkan kekurangan dalam Rupiah dan meminta input ulang.
3. Nominal harus berupa bilangan Rupiah bulat. Input tidak valid juga memakai satu percobaan. Enter kosong membatalkan pembayaran secara eksplisit.
4. Jika nominal mencukupi, CLI meneruskan checkout ke `transaction_create` satu kali. Uang lebih tetap diterima dan kembalian dihitung seperti sebelumnya.
5. Jika total berubah antara penawaran dan checkout karena harga/promo/PPN, backend mengembalikan kode status khusus. CLI memuat ulang total dari server dan meminta nominal baru dengan sisa percobaan.
6. Jika tiga percobaan tetap tidak mencukupi, transaksi dibatalkan. Tidak ada transaksi/invoice yang disimpan dan tidak ada pengurangan stok akibat checkout. Kasir kembali ke menu Transaksi, sesuai pola CLI yang ada.

## Penyempurnaan UX kasir

- Daftar barang pada checkout hanya menampilkan barang aktif dengan stok lebih dari nol. Produk stok 0 tidak lagi memenuhi daftar yang dipilih kasir.
- Jumlah produk aktif stok 0 diinformasikan terpisah.
- Input ID dan kuantitas dinormalisasi serta divalidasi sebagai bilangan bulat positif; ID barang yang sama tidak boleh dimasukkan dua kali.
- Total, kekurangan, dan nominal pembayaran menggunakan formatter Rupiah Indonesia.

## Perubahan teknis

- `transaction_create` mengembalikan status `5` secara khusus untuk pembayaran kurang; status `3` tetap digunakan untuk keranjang/stok/HPP yang tidak siap.
- Handler API memetakan status `5` ke respons 422 dengan pesan pembayaran yang spesifik.
- CLI mengelola maksimum tiga input pembayaran dan tidak mengirim request checkout ketika nominal masih kurang.
- Database schema dan data tidak berubah. Tidak ada migration v6.2.

## Pengujian

- Tiga nominal yang kurang membatalkan transaksi tanpa memanggil checkout.
- Nominal kurang lalu nominal cukup menyimpan checkout tepat satu kali.
- Total yang berubah pada pemeriksaan server memicu quote ulang dan percobaan pembayaran lanjutan.
- Enter kosong membatalkan pembayaran tanpa checkout.
- Smoke test, regression test, dan syntax check lulus.
