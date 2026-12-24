# MINI MART v6.7.1 — CLI branding alignment

Rilis patch ini menyelaraskan identitas aplikasi pada seluruh tampilan terminal (CLI) dengan Web GUI yang sebelumnya sudah menggunakan nama MINI MART.

## Perubahan

- Header menu utama CLI menampilkan `MINI MART`.
- Header bukti pembayaran/struk CLI menampilkan `MINI MART`.
- Judul Detail Laporan dan Laporan Keuangan CLI menampilkan `MINI MART`.
- Catatan ringkasan laporan CLI menyebut `MINI MART`.
- Pesan Setup Admin, helper pemeriksaan expired, serta helper migrasi database yang dijalankan melalui terminal menggunakan nama `MINI MART`.
- README dan komentar konfigurasi yang terlihat oleh pengelola diperbarui agar konsisten.

## Yang sengaja tidak diubah

- Nama database `mini_pos`.
- Variabel dan fungsi internal seperti `MINI_POS_ROOT`, `MINI_POS_DB_CONFIG`, dan `mini_pos_format_idr`.
- Direktori proyek, URL `mini-pos.local`, document root `/var/www/mini-pos`, nama file konfigurasi, dan jalur backup lama.
- Business logic, skema database, API, Web GUI, serta seluruh alur transaksi dan persediaan.

Tidak ada migrasi atau perubahan database. Perubahan hanya pada teks identitas terminal dan metadata rilis.
