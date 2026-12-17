# Instalasi MINI POS v4.4 di Ubuntu

Ekstrak ZIP ke folder sementara. Dari dalam folder paket, jalankan:

```bash
bash bin/install-ubuntu-source.sh /home/USER/SistemKasir-Point-of-Sale
cd /home/USER/SistemKasir-Point-of-Sale
bash tests/smoke.sh
bash bin/deploy-web-ubuntu.sh /var/www/mini-pos
```

Installer membuat backup source serta mempertahankan `config/database.conf`, `storage/sessions`, dan `.git`. Deployment membuat backup Web GUI, mempertahankan konfigurasi database dan sesi Apache, memeriksa konfigurasi Apache, lalu reload Apache.

Buka `http://mini-pos.local/login.html` dan lakukan hard refresh (`Ctrl+Shift+R`). Cache-buster halaman telah dinaikkan ke `4.4.0`.

Tidak ada perubahan skema database pada v4.4.0. Jangan menjalankan ulang `schema.sql`, `seed.sql`, atau migrasi v1/v2 untuk pembaruan ini.
