# MINI POS v4.1 — Catatan Rilis

## Basis rilis
Paket ini dibangun langsung dari `MINI_POS_v3.0_UBUNTU_FINAL.zip` yang diberikan sebagai basis Ubuntu. Perubahan berfokus pada Web GUI; kontrak API, business logic Bash, CLI, skema database v3.0, dan perhitungan keuangan tidak diubah.

## Perubahan Web GUI

1. **Tema Light/Dark**
   - Kartu ringkasan stok menggunakan token warna tema, bukan latar putih tetap.
   - Kartu Pengaturan PPN dan Promo Barang mengikuti warna surface, teks, input, dan tabel tema aktif.
   - Kontras Light ditingkatkan dan ukuran teks umum dinaikkan agar lebih mudah dibaca.

2. **Pusat Petunjuk**
   - Tombol `?` ditambahkan di samping tombol tema pada seluruh halaman terautentikasi.
   - Petunjuk memuat rumus laba kotor berbasis batch FEFO, persediaan/modal batch, PPN, produk, stok masuk/keluar, valuasi stok lama, promo, transaksi, struk, laporan, dan koneksi sistem.
   - Blok rumus di halaman Laporan Keuangan dipindahkan ke pusat petunjuk agar ringkasan laporan tetap lebih rapi.

3. **Identitas Admin**
   - Semua halaman memakai bentuk identitas yang konsisten: avatar inisial, label Admin, dan username dari `auth.me`.

4. **Status sistem**
   - Area bawah sidebar menampilkan status koneksi Web GUI ke API CGI/Bash dan MariaDB.
   - Pemeriksaan dilakukan saat halaman dibuka dan diulang berkala selama tab aktif.
   - Status: memeriksa, terhubung, atau koneksi terputus.

5. **Struk**
   - Tampilan struk dirapikan dengan susunan metadata, item, diskon, PPN, total, pembayaran, dan kembalian.
   - Tombol `Unduh PDF` ditambahkan di sebelah kiri `Cetak Struk`.
   - PDF dibuat di browser tanpa layanan eksternal atau library tambahan.
   - Data internal batch/HPP/modal tidak ditampilkan kepada pembeli.

## Database
Tidak ada migration database baru pada v4.1. Database v3.0 yang telah disiapkan tetap digunakan. Jangan menjalankan ulang migration v1/v2 hanya karena memperbarui source ke v4.1.

## Verifikasi yang dilakukan
- Pemeriksaan sintaks JavaScript dengan `node --check`.
- Pemeriksaan sintaks Bash untuk seluruh script executable.
- Pemeriksaan struktur HTML dan konsistensi elemen tombol/modal utama.
- Smoke/regression suite proyek dijalankan jika tersedia di lingkungan pengujian.

## Batas verifikasi
Koneksi Apache CGI, pencetakan fisik, dan pengunduhan PDF pada browser Ubuntu harus dites pada instalasi lokal. PDF bersifat satu halaman panjang (format struk) dengan font standar, tanpa dependensi pihak ketiga.
