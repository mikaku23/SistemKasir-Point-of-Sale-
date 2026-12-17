# Instalasi MINI POS v4.6 di Ubuntu

Pembaruan v4.6 memberi jarak yang jelas antara panel Daftar Persediaan dan Riwayat Pergerakan Stok: 24px pada desktop dan 18px pada layar kecil.

## 1. Pasang source
Ekstrak ZIP ke folder sementara, lalu jalankan dari folder paket:

```bash
bash bin/install-ubuntu-source.sh /home/haliq/SistemKasir-Point-of-Sale
```

Installer membuat backup dan mempertahankan `.git`, `config/database.conf`, serta sesi.

## 2. Jalankan tes

```bash
cd /home/haliq/SistemKasir-Point-of-Sale
bash tests/smoke.sh
```

## 3. Perbarui Apache Web GUI

```bash
bash bin/deploy-web-ubuntu.sh /var/www/mini-pos
sudo systemctl restart apache2
```

Buka `http://mini-pos.local/pages/inventory.html`, lalu tekan `Ctrl+Shift+R`. Pastikan terdapat jarak antara panel Daftar Persediaan dan Riwayat Pergerakan Stok.

## Database
Tidak ada perubahan database pada v4.6. Jangan jalankan migrasi, `schema.sql`, atau `seed.sql` untuk pembaruan ini.
