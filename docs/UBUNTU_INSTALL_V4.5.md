# Instalasi MINI POS v4.5 di Ubuntu

Paket ini memperbarui tampilan dashboard agar satu pola dengan semua halaman operasional. Perubahan mencakup sidebar, indikator koneksi, identitas Admin, tema, tipografi, ringkasan metrik, dan aksi cepat.

## Instalasi source

Ekstrak ZIP ke folder sementara, lalu jalankan:

```bash
bash bin/install-ubuntu-source.sh /home/USER/SistemKasir-Point-of-Sale
```

Jalankan pengujian dan deploy ke Apache:

```bash
bash tests/smoke.sh
bash bin/deploy-web-ubuntu.sh /var/www/mini-pos
```

Lakukan hard refresh browser (`Ctrl+Shift+R`). Semua halaman menggunakan cache-buster `4.5.0`.

## Database

Tidak ada perubahan business logic atau skema database. Jangan jalankan ulang `schema.sql`, `seed.sql`, atau migrasi v1/v2 untuk pembaruan ini.
