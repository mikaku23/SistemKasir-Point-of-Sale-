# Catatan v6.1 — Tidak ada migrasi database baru

Jika database sudah berhasil diperiksa sebagai lengkap pada v6.0, pembaruan v6.1 hanya mengubah tampilan kode/ID kosong dan isi Petunjuk. Jangan jalankan `upgrade-db-v6.sh --apply` lagi. Panduan di bawah ini adalah prosedur satu kali untuk memigrasikan database dari versi sebelum v6.0.

---

# Upgrade MINI POS v6.0 di Ubuntu

Panduan ini untuk memperbarui proyek yang sudah memiliki database `mini_pos` (v5.x dan sebelumnya yang sudah memiliki Supplier/Batch) ke format kode otomatis v6.0. Upgrade mempertahankan data dan tidak melakukan DROP DATABASE.

## 1. Backup source dan database

Installer membuat backup source. Helper database membuat dump SQL sebelum mengubah skema/kode. Pastikan ruang disk cukup dan jangan menghapus backup hasil helper.

## 2. Pasang source

Ekstrak ZIP ke folder sementara, lalu:

```bash
cd /tmp/mini-pos-v6/MINI_POS_v6.0_UBUNTU_FINAL
bash bin/install-ubuntu-source.sh /home/haliq/SistemKasir-Point-of-Sale
```

Installer mempertahankan `.git`, `config/database.conf`, dan isi sesi lokal.

## 3. Uji source

```bash
cd /home/haliq/SistemKasir-Point-of-Sale
bash tests/smoke.sh
```

## 4. Periksa database sebelum mengubahnya

```bash
bash bin/upgrade-db-v6.sh --check
```

Helper memeriksa kolom/index `batch_code` dan `checkout_token`, format kode barang/supplier/invoice/batch, serta snapshot kode barang lama.

## 5. Terapkan pembaruan jika diperlukan

Jika status menyatakan database perlu pembaruan:

```bash
bash bin/upgrade-db-v6.sh --apply
```

Helper akan membuat backup di `~/mini-pos-backups/` terlebih dahulu. Setelah selesai, periksa ulang:

```bash
bash bin/upgrade-db-v6.sh --check
```

Target akhir adalah semua komponen `1/1`, semua jumlah kode salah `0`, dan status format kode otomatis v6.0 lengkap.

Jalankan `--apply` hanya bila `--check` menyatakan perlu. Jangan mengulang SQL migrasi secara manual jika helper gagal di tengah; simpan pesan error dan backup untuk pemeriksaan.

## 6. Deploy GUI Apache

```bash
bash bin/deploy-web-ubuntu.sh /var/www/mini-pos
sudo systemctl restart apache2
```

Buka `http://mini-pos.local/login.html`, lalu hard refresh browser.

## 7. Format kode

Lihat `docs/CODE_FORMATS_V6.md`. Kode BRG, SUP, INV, dan BATCH dibuat backend otomatis. Pengguna tidak lagi menginput kode manual.

## Peringatan

- Jangan menjalankan `DROP DATABASE` atau `schema.sql` pada database yang sudah berisi data.
- Jangan mengimpor `seed.sql` ke database yang sudah digunakan kecuali memang menginginkan data contoh; seed hanya untuk instalasi baru/pengujian.
- Migrasi invoice lama memakai suffix deterministik tiga digit untuk backfill; invoice baru memakai tiga digit acak.
- Batch lama tanpa supplier tetap menggunakan `SSS=000`. Sistem tidak menebak supplier historis.
