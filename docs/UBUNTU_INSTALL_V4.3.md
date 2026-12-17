# Instalasi MINI POS v4.3 di Ubuntu

## Memasang source
1. Ekstrak ZIP ke direktori sementara.
2. Pastikan source target saat ini memiliki `config/database.conf`.
3. Jalankan installer:

```bash
bash bin/install-ubuntu-source.sh /home/USER/SistemKasir-Point-of-Sale
```

Installer membuat backup source dan mempertahankan `config/database.conf`, `storage/sessions`, serta `.git`.

## Memperbarui Web GUI Apache

```bash
cd /home/USER/SistemKasir-Point-of-Sale
bash tests/smoke.sh
bash bin/deploy-web-ubuntu.sh /var/www/mini-pos
```

Deployment membuat backup, menyinkronkan source v4.3 ke folder Apache, mempertahankan konfigurasi database dan sesi, menjalankan `apachectl configtest`, kemudian reload Apache. Pastikan VirtualHost memakai `/var/www/mini-pos/web` sebagai DocumentRoot dan `/var/www/mini-pos/cgi-bin` sebagai ScriptAlias.

## Pemeriksaan

Buka `http://mini-pos.local/login.html`, lakukan hard refresh (`Ctrl+Shift+R`), lalu uji login, status koneksi, menu stok Dark/Light, pengaturan PPN/promo, serta cetak/unduh struk.

Database v3.0 tidak berubah. Tidak perlu menjalankan schema import, seed, atau migrasi database untuk v4.3.
