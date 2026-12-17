# MINI POS — Pengelolaan Stok (v2)

Pemilik modul: **Rafis**. Nama modul teknis: `inventory`.

## File modul

```text
lib/modules/inventory.sh
cli/modules/inventory.sh
lib/api/routes/inventory.sh
web/pages/inventory.html
web/assets/js/modules/inventory.js
tests/modules/inventory.sh
```

Business logic tetap berada di `lib/modules/inventory.sh`; CLI dan Web hanya mengumpulkan input dan menampilkan respons.

## Alur stok

### IN — stok masuk

Setiap penerimaan barang wajib memilih supplier aktif, lalu mencatat produk, jumlah, modal per unit, masa berlaku (hari) dan catatan opsional. `0` hari berarti tanpa pelacakan expired. Sistem membuat satu `inventory_batches` baru dan menyimpan `supplier_id` pada batch tersebut.

- Modal batch = jumlah diterima × modal/unit.
- Nilai persediaan berjalan = jumlah nilai seluruh sisa batch.
- HPP rata-rata tampilan = nilai persediaan berjalan ÷ jumlah unit tersisa.
- Penerimaan berikutnya membuat batch terpisah, bukan menimpa modal batch lama.

### OUT dan penurunan ADJUSTMENT

Pengurangan stok mengambil batch dengan FEFO (tanggal expired paling dekat lebih dahulu). Setiap alokasi disimpan pada `stock_movement_batch_details`. Stok tidak boleh negatif atau berbeda dari total batch. Alasan/catatan wajib.

### ADJUSTMENT naik

Input adalah **stok target akhir**, bukan jumlah penambahan. Jika target lebih besar, sistem meminta modal/unit dan hari expired untuk selisih baru; selisih menjadi batch baru dengan movement `ADJUSTMENT`. Sistem tidak menebak nilai persediaan.

### Valuasi saldo lama

Setelah database v1 di-upgrade, produk lama dapat memiliki stok agregat tanpa batch. Menu `[8] Valuasi saldo stok lama` membentuk batch pembuka yang sama jumlahnya dengan stok yang sudah ada dan tidak menambah quantity. Catat modal dan expiry yang bisa dipertanggungjawabkan. Fitur hanya bekerja untuk stok positif yang belum memiliki batch.

### Kedaluwarsa

Batch dianggap kedaluwarsa setelah tanggal `expires_on` terlewati (`expires_on < CURDATE()`). Sisa quantity batch dikeluarkan dari produk dan dicatat sebagai movement `EXPIRED`. Sweep berjalan saat CLI mulai, request API terautentikasi, sebelum operasi stok/checkout, dan bisa dijadwalkan dengan `bin/expire-stock.sh`.

## Menu CLI

1. Lihat seluruh stok barang aktif.
2. Lihat stok menipis.
3. Cari stok barang.
4. Stok masuk (IN).
5. Stok keluar manual (OUT).
6. Penyesuaian stok aktual (ADJUSTMENT).
7. Riwayat pergerakan stok termasuk SALE/EXPIRED.
8. Valuasi saldo stok lama.
9. Kelola Supplier (lihat, cari, detail, tambah, edit, nonaktifkan/aktifkan kembali).
0. Kembali.

Tabel CLI membedakan jumlah stok, minimum stok, HPP rata-rata per unit, nilai persediaan tersisa, tanggal expired terdekat, dan sisa hari. “Nilai stok” bukan total historis semua pembelian; nilai historis setiap receipt terlihat pada movement/batch details.

## Fungsi backend

```bash
inventory_add USER_ID PRODUCT_ID QUANTITY UNIT_COST EXPIRY_DAYS NOTES IN|ADJUSTMENT SUPPLIER_ID
# IN wajib supplier_id aktif; ADJUSTMENT dan valuasi saldo lama menggunakan 0/NULL.
inventory_issue USER_ID PRODUCT_ID QUANTITY [NOTES]
inventory_adjust USER_ID PRODUCT_ID TARGET_STOCK [UNIT_COST EXPIRY_DAYS] NOTES
inventory_opening_valuation USER_ID PRODUCT_ID UNIT_COST EXPIRY_DAYS NOTES
inventory_list [SEARCH] [LOW_STOCK:0|1]
inventory_history [PRODUCT_ID] [all|IN|OUT|ADJUSTMENT|SALE|EXPIRED] [LIMIT:1..100]
inventory_expire_due USER_ID
```

HTTP POST memerlukan session + CSRF; identitas Admin berasal dari session, bukan body request. Supplier master dikelola melalui `cli/modules/suppliers.sh` dan `web/pages/suppliers.html`; business rules berada di `lib/modules/suppliers.sh`. API menyediakan `inventory.list`, `inventory.history`, `inventory.add`, `inventory.issue`, `inventory.adjust`, dan `inventory.opening_valuation`.

## Uji dan kode hasil

```bash
bash -n lib/modules/inventory.sh
bash -n cli/modules/inventory.sh
bash -n lib/api/routes/inventory.sh
node --check web/assets/js/modules/inventory.js
bash tests/modules/inventory.sh
bash tests/smoke.sh
```

Database mock tests bukan pengganti pengujian InnoDB. Tes stok IN, FEFO OUT, expired, adjustment, dan valuasi saldo lama pada DB testing sebelum dipakai sungguhan.

Return code: `0` sukses; `1` input tidak valid; `2` database/operasi internal gagal; `3` konflik kondisi bisnis (stok kurang, barang nonaktif, HPP kosong, atau saldo aggregate/batch tidak sama). Semua mutasi berjalan atomik; kesalahan harus dibatalkan, bukan dianggap sukses.
