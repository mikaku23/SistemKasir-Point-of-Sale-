# MINI POS 4.3.0 — Perbaikan Konsistensi UI dan Struk Thermal

## Perubahan utama
- Sidebar dan navigasi dibuat dari satu definisi bersama pada seluruh halaman aplikasi.
- Status koneksi menggunakan endpoint publik `system.health` yang benar-benar menguji koneksi MariaDB melalui backend Bash/CGI.
- Halaman login menampilkan tema, pusat petunjuk, dan indikator koneksi sistem dengan gaya visual yang konsisten.
- Kartu ringkasan stok dan pengaturan transaksi mendapat override tema yang lebih kuat agar warna permukaan dan teks mengikuti Light/Dark.
- Tipografi antarmuka disatukan; struk memakai font monospace khusus thermal agar tampil menyerupai cetakan kasir.
- Struk dirancang ulang untuk lebar thermal 80 mm, dengan header, metadata, daftar barang, total, diskon, PPN, pembayaran, dan kembalian.
- Unduhan PDF menggunakan font Courier bawaan PDF dan struktur cross-reference yang diperbaiki.
- CSS cetak memakai lebar 80 mm dan menyembunyikan elemen selain struk.
- Cache-buster seluruh halaman dinaikkan ke `4.3.0`.

## Database
Tidak ada perubahan skema database pada 4.3.0. Tidak perlu menjalankan migrasi, schema import, atau seed ulang.
