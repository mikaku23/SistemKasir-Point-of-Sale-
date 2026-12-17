# Instalasi MINI POS v4.1 di Ubuntu

v4.1 adalah pembaruan Web GUI di atas source dan skema database v3.0. Tidak ada migration database baru.

## Memasang source
1. Ekstrak ZIP ini ke direktori sementara, bukan langsung ke folder proyek.
2. Pastikan folder target sudah memiliki `config/database.conf`.
3. Jalankan installer dari folder hasil ekstrak:

```bash
bash bin/install-ubuntu-source.sh /home/USER/SistemKasir-Point-of-Sale
```

Installer membuat backup source dan mempertahankan `config/database.conf`, `storage/sessions`, serta `.git`.

## Memperbarui Web GUI Apache

Jika Apache melayani salinan di `/var/www/mini-pos`, jalankan dari source utama:

```bash
cd /home/USER/SistemKasir-Point-of-Sale
bash bin/deploy-web-ubuntu.sh /var/www/mini-pos
```

Helper membuat backup deployment, menyinkronkan source v4.1, mempertahankan `config/database.conf` dan sesi pada folder Apache, memeriksa konfigurasi Apache, lalu reload layanan. Pastikan VirtualHost yang aktif memang memakai `/var/www/mini-pos/web` sebagai DocumentRoot dan folder `cgi-bin` dari root tersebut sebagai CGI path. Bila path berbeda, berikan path target yang benar.

## Pemeriksaan

```bash
cd /home/USER/SistemKasir-Point-of-Sale
bash tests/smoke.sh
bash bin/pos.sh
```

Database v3.0 yang sudah lengkap tetap digunakan. Tidak perlu menjalankan `schema.sql`, `seed.sql`, atau migration v1/v2 saat memperbarui ke v4.1. Setelah deployment, buka GUI dan lakukan hard refresh dengan `Ctrl+Shift+R`.
