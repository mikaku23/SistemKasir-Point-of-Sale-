# MINI POS v4.3 — Catatan Rilis

## Dasar perubahan
Paket v4.3 dibuat dari ZIP source `SistemKasir-Point-of-Sale.zip` yang diberikan pada percakapan ini. Fokus perubahan adalah antarmuka Web dan output struk; business logic Bash, kontrak transaksi, CLI, dan skema database v3.0 tidak diubah.

## 1. Shell dan navigasi
- Sidebar di semua halaman authenticated dibuat dari satu definisi navigasi.
- Penanda menu aktif mengikuti `body[data-page]`.
- Area status koneksi dan tombol keluar dibangun secara konsisten pada setiap halaman.
- Chip identitas Admin dinormalisasi dari respons `auth.me`.

## 2. Status koneksi
- Ditambahkan endpoint publik minimal `GET /cgi-bin/api.cgi?action=system.health`.
- Endpoint menjalankan `db_ping` melalui konfigurasi database aplikasi.
- Respons hanya menyatakan connected/unavailable; tidak mengungkap kredensial atau detail server.
- Status tampil pada sidebar dan halaman login, serta diperiksa ulang setiap 30 detik ketika tab aktif.

## 3. Tema dan tipografi
- Kartu ringkasan stok dan pengaturan transaksi mendapat override spesifik untuk mode terang/gelap yang mengatasi style lama di halaman.
- Seluruh antarmuka menggunakan satu font sans-serif yang konsisten.
- Ukuran teks navigasi, label, tabel, dan informasi sekunder distandarkan agar lebih mudah dibaca.
- Halaman login diselaraskan dengan bahasa visual dashboard serta tetap menyediakan tema dan pusat petunjuk.

## 4. Struk thermal
- Preview dan cetak menggunakan struktur thermal 80 mm dengan font monospace Courier-like, huruf kapital untuk nama barang, metadata, garis putus-putus, kolom kuantitas/harga, dan total belanja.
- PDF diunduh secara lokal memakai font Type 1 Courier/Courier-Bold bawaan PDF.
- Cross-reference table PDF hanya dibuat sekali; `startxref` diuji mengarah ke offset yang benar.
- HPP, modal batch, ID batch, dan data internal tidak dicetak pada bukti pelanggan.
- Tombol Unduh PDF diletakkan di kiri tombol Cetak.

## Database
Tidak ada migrasi database baru pada v4.3. Database v3.0 tetap digunakan.

## Verifikasi
- Sintaks seluruh Bash dan JavaScript diperiksa.
- Smoke/regression tests proyek dijalankan.
- UI regression test memeriksa tema, shell, login, health endpoint, versi aset, dan receipt actions.
- PDF test memeriksa header, xref tunggal, offset `startxref`, font Courier, nomor invoice, subtotal/PPN, dan tidak adanya data HPP internal.

Integrasi Apache di komputer Ubuntu dan pencetakan fisik tetap perlu diuji pada perangkat/instalasi pengguna.
