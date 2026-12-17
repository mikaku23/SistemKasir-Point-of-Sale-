# Changelog MINI POS v2.2.3

Tanggal: 17 Desember 2026

## Perbaikan

- Memperbaiki validasi `transactions.calculate` yang gagal pada sebagian lingkungan Git Bash/MSYS.
- Menghapus ketergantungan filter jq `all(generator; condition)` pada jalur validasi item transaksi.
- Mengganti process substitution di pengumpulan item transaksi dengan penangkapan output jq ke variabel, sehingga kegagalan parsing lebih mudah dideteksi dan jalur Windows lebih stabil.
- Menggunakan validator per item yang tetap memastikan `product_id` dan `quantity` berupa JSON number, bilangan bulat, positif, dan dalam batas aman.
- Mempertahankan pemeriksaan session, CSRF, otoritas harga/stok di backend, dan pemetaan error.
- Menambahkan diagnostic pada test untuk menampilkan status API, pesan, dan versi jq jika tes validasi gagal.

## Database

Tidak ada migration atau perubahan schema. Database `mini_pos` yang telah dipakai pada v2.2.2 tetap dapat digunakan.

## Verifikasi

- `bash tests/api_transactions.sh` — lulus.
- `bash tests/smoke.sh` — lulus seluruh rangkaian pada lingkungan build Linux.
- Pemeriksaan `bash -n` pada skrip Bash/CGI — lulus.

Pengujian langsung pada jq.exe Windows pengguna tetap perlu dikonfirmasi melalui Git Bash di komputernya.
