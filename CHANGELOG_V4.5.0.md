# MINI POS v4.5.0 — Dashboard UI Consistency

## Perubahan
- Dashboard menggunakan kelas halaman eksplisit `dashboard-page` dan struktur markup yang setara dengan halaman operasional lainnya.
- Sidebar desktop, tablet, dan mobile dipertegas agar konsisten: brand, navigasi, indikator koneksi Bash + MariaDB, dan tombol keluar.
- Area topbar diseragamkan: tombol tema, tombol petunjuk, dan identitas Admin dengan avatar.
- Tipografi dashboard menggunakan font stack global `DM Sans` dan ukuran yang selaras dengan halaman lain.
- Ringkasan aktivitas ditata ulang dengan heading bagian, kartu metrik lebih lapang, dan teks penjelas terbaca.
- Aksi cepat diperluas ke transaksi, stok, dan manajemen barang.
- Cache-buster seluruh halaman dinaikkan menjadi `4.5.0`.

## Kompatibilitas
- Tidak ada perubahan pada business logic Bash, API CGI, modul CLI, atau struktur database.
- Tidak memerlukan migrasi database.
