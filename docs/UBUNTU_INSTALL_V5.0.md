# Upgrade MINI POS v5.0 di Ubuntu

1. Backup source dan pastikan `config/database.conf` lokal tetap ada.
2. Install source v5.0 memakai `bin/install-ubuntu-source.sh /home/USER/SistemKasir-Point-of-Sale`.
3. Periksa schema: `bash bin/upgrade-db-v5.sh --check`.
4. Backup dan terapkan migrasi supplier: `bash bin/upgrade-db-v5.sh --apply`.
5. Tes: `bash tests/smoke.sh`.
6. Deploy GUI: `bash bin/deploy-web-ubuntu.sh /var/www/mini-pos`.
7. Restart Apache dan hard refresh browser.

Data batch lama dibiarkan tanpa supplier (`NULL`). Supplier tidak direkonstruksi dari catatan lama secara otomatis. Buat master supplier melalui menu Supplier; pilih supplier saat mencatat stok masuk (IN) berikutnya.


## Catatan v5.0.1

Pada MariaDB, `information_schema.statistics` menghasilkan satu baris per kolom indeks. Indeks komposit `(supplier_id, received_at)` memiliki dua baris, tetapi tetap satu indeks. Helper v5.0.1 menghitung `COUNT(DISTINCT index_name)` sehingga database yang sudah berhasil menerima migrasi v5.0 tidak akan salah dilaporkan belum lengkap. Jalankan `--check`; jangan mengulang migrasi yang komponennya sudah tersedia.


## Catatan v5.3.0 — Perbaikan detail supplier

Update v5.3.0 memperbaiki query `supplier_detail` agar derived table riwayat penerimaan memfilter `supplier_id` memakai ID numerik yang sudah divalidasi. Ini memperbaiki pesan `Unknown column 's.id' in 'WHERE'` pada MariaDB. Tidak ada migrasi database baru. Setelah memasang source v5.3.0, jalankan smoke test; jangan jalankan ulang migrasi supplier karena skema v5.0 sudah tersedia.
