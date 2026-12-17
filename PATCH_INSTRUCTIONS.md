# MINI POS v4.4 — Pembaruan Ubuntu

Pembaruan ini khusus memperbaiki kartu ringkasan stok yang masih putih pada tema gelap. CSS halaman stok tidak lagi mengatur warna latar sendiri; stylesheet bersama mengatur warna kartu melalui ID khusus dan selector tema yang lebih kuat. Semua halaman memakai cache-buster `4.4.0`.

## 1. Pasang source
Ekstrak ZIP ke folder sementara, kemudian jalankan dari folder paket:

```bash
bash bin/install-ubuntu-source.sh /home/haliq/SistemKasir-Point-of-Sale
```

Installer membuat backup source dan mempertahankan `.git`, `config/database.conf`, serta sesi.

## 2. Jalankan tes

```bash
cd /home/haliq/SistemKasir-Point-of-Sale
bash tests/smoke.sh
```

## 3. Perbarui Web GUI Apache

```bash
bash bin/deploy-web-ubuntu.sh /var/www/mini-pos
sudo systemctl restart apache2
```

Buka `http://mini-pos.local/pages/inventory.html`, lalu tekan `Ctrl+Shift+R`. Pastikan kartu Produk Aktif, Total Unit Stok, Stok Menipis, dan Belum Tervaluasi berubah menjadi biru gelap pada tema gelap, dengan teks terang yang terbaca.

## Database
Tidak ada perubahan business logic, API, maupun skema database pada v4.4. Tidak perlu menjalankan migrasi, `schema.sql`, atau `seed.sql`.
