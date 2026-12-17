# MINI POS v4.1

## Fokus perbaikan

- Menyatukan struktur status koneksi dan tombol keluar di sidebar semua halaman.
- Menyediakan tombol Petunjuk di semua halaman yang memiliki toolbar, termasuk halaman login.
- Menyamakan tampilan identitas Admin pada seluruh menu dan memperbesar ukuran teks.
- Memperkuat kontras kartu ringkasan stok serta kartu konfigurasi PPN/promo pada tema gelap dan terang.
- Memindahkan rumus keuntungan dari laporan ke Pusat Petunjuk; laporan tetap fokus pada kesimpulan dan rincian data.
- Memperbaiki hierarki struk thermal pelanggan dan generator PDF agar label/nilai sejajar, panjang dokumen mengikuti isi, dan HPP internal tidak ditampilkan.
- Memperbarui cache-buster aset menjadi 4.1.0 agar browser tidak terus memakai file lama.

## Database dan backend

Tidak ada perubahan schema, migrasi, kontrak API, atau business logic Bash. Database v3.0 yang sudah berjalan tetap digunakan.

## Pengujian

Rilis menyertakan pemeriksaan statis UI, regresi generator PDF, pemeriksaan sintaks JS/Bash, serta suite smoke/regresi proyek. Pengujian server/browser langsung perlu dilakukan pada instalasi Apache dan MariaDB target.
