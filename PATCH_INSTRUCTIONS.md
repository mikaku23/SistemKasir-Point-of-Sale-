# Patch MINI POS v6.1

v6.1 tidak mengubah skema atau data database; tidak perlu menjalankan migrasi.

Rilis v6.1 menyeragamkan tampilan nilai kode/ID yang tidak tersedia menjadi 0, serta memperjelas petunjuk format kode otomatis Barang, Supplier, Invoice, dan Batch. Kode dihasilkan oleh business logic Bash setelah ID database tersedia; kode tidak diminta dari CLI maupun Web GUI. Aturan rinci tersedia di `docs/CODE_FORMATS_V6.md`.

## Perubahan kode

- Barang: `BRG-YY-NNN` (tahun dibuat + ID minimum tiga digit).
- Supplier: `SUP-YY-NNN` (tahun dibuat + ID minimum tiga digit).
- Invoice: `INV-YYMMDD-NNNN-RRR` (tanggal, ID minimum empat digit, suffix tiga digit).
- Batch: `BATCH-NNNN-PPP-SSS-YYMMDD` (ID batch, tiga digit akhir ID barang/supplier, tanggal masuk; `SSS=000` tanpa supplier).
- CLI riwayat pergerakan menampilkan modal/unit dan total modal dalam format Rupiah, bersama kode batch/supplier.
- Update data barang/supplier tidak mengganti kode otomatis.
- Database helper backfill mempertahankan data lama dan membuat backup.

## Upgrade Ubuntu

```bash
bash bin/install-ubuntu-source.sh /home/haliq/SistemKasir-Point-of-Sale
cd /home/haliq/SistemKasir-Point-of-Sale
bash tests/smoke.sh
bash bin/upgrade-db-v6.sh --check
```

Jika pemeriksaan menyatakan perlu pembaruan:

```bash
bash bin/upgrade-db-v6.sh --apply
bash bin/upgrade-db-v6.sh --check
```

Lalu deploy GUI:

```bash
bash bin/deploy-web-ubuntu.sh /var/www/mini-pos
sudo systemctl restart apache2
```

Jangan import ulang `schema.sql`/`seed.sql` dan jangan reset database yang sudah berisi data. Baca `docs/UBUNTU_UPGRADE_V6.md` sebelum upgrade.
