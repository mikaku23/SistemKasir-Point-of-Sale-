# MINI POS 4.4.0 — Perbaikan Final Kartu Ringkasan Stok

## Perubahan
- Memperbaiki kartu ringkasan stok yang tetap putih pada tema gelap.
- Menghapus deklarasi warna/background ganda dari CSS inline halaman stok; warna kartu sekarang hanya dikendalikan stylesheet bersama.
- Menambahkan selector berbasis ID dengan prioritas tinggi dan warna latar gelap yang eksplisit (`#17263d`) beserta teks kontras.
- Menaikkan cache-buster semua halaman menjadi `4.4.0` agar browser mengambil CSS/JavaScript baru setelah deployment.
- Menambahkan regression test yang mencegah kasus kartu putih pada tema gelap terulang.

## Database
Tidak ada perubahan business logic, API, atau skema database. Tidak perlu migrasi, import schema, maupun seed ulang.
