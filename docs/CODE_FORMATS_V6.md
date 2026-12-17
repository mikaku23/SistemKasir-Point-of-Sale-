# Format Kode Otomatis MINI POS v6.1

Semua kode identitas dibuat otomatis oleh backend Bash setelah database menetapkan primary key. Pengguna CLI maupun Web GUI tidak mengisi atau mengubah kode secara manual. ID numerik tetap menjadi primary key; kode hanya identitas tampilan.

## Aturan tampilan data kosong

- Jika nilai ID/kode tidak tersedia, tampilkan `0`, bukan tanda `-` atau `—`.
- Jika kode tersedia tetapi nama/deskripsi pasangannya kosong, tampilkan `0` untuk bagian nama. Contoh: `BRG-26-003 — 0`.
- `0` adalah penanda tidak tersedia pada tampilan, bukan ID database yang dapat dipakai untuk membuat relasi.
- Di dalam kode batch, segmen supplier `000` secara khusus berarti batch tidak terhubung ke supplier. Jangan mengubahnya menjadi kode supplier buatan.
- Field teks opsional yang bukan identitas (misalnya email, alamat, catatan) boleh tetap menampilkan keterangan seperti `—` atau `Belum diisi`.
- HPP/biaya yang belum diketahui tetap ditandai `Belum lengkap`/`Belum valuasi`; jangan ditampilkan sebagai Rp0 karena itu dapat disalahartikan sebagai modal benar-benar nol.

## 1. Barang

Format: `BRG-YY-NNN`

- `BRG`: Barang.
- `YY`: dua digit tahun berdasarkan `products.created_at`.
- `NNN`: ID barang, panjang minimum tiga digit, ditambahkan nol di depan bila perlu.
- ID tidak dipotong. ID 3 pada 2026 menjadi `BRG-26-003`; ID 1003 menjadi `BRG-26-1003`.

## 2. Supplier

Format: `SUP-YY-NNN`

- `SUP`: Supplier.
- `YY`: dua digit tahun berdasarkan `suppliers.created_at`.
- `NNN`: ID supplier, minimum tiga digit dan tidak dipotong.
- Contoh ID 5 pada 2026 menjadi `SUP-26-005`.

## 3. Transaksi / Invoice

Format: `INV-YYMMDD-NNNN-RRR`

- `INV`: Invoice/transaksi.
- `YYMMDD`: tanggal transaksi dalam urutan tahun, bulan, hari.
- `NNNN`: ID transaksi, panjang minimum empat digit. ID 1 menjadi `0001`; ID lebih panjang tetap utuh.
- `RRR`: angka acak tiga digit (000–999) sebagai pembeda kode tampilan.
- Contoh: `INV-260408-0001-092` berarti transaksi tanggal 8 April 2026, ID transaksi 1, suffix acak 092.
- ID transaksi tetap menjadi identitas internal utama; `checkout_token` digunakan backend untuk verifikasi commit dan pencegahan checkout ganda.

## 4. Batch persediaan

Format: `BATCH-NNNN-PPP-SSS-YYMMDD`

- `BATCH`: batch persediaan.
- `NNNN`: ID batch, minimum empat digit dan tidak dipotong.
- `PPP`: tiga digit terakhir ID barang. ID 1003 menghasilkan `003`.
- `SSS`: tiga digit terakhir ID supplier. ID 1005 menghasilkan `005`; `000` berarti tidak ada supplier yang tercatat pada batch.
- `YYMMDD`: tanggal penerimaan `inventory_batches.received_at`.
- Contoh: `BATCH-0009-003-005-260112` berarti batch ID 9, barang ID berakhiran 003, supplier ID berakhiran 005, diterima 12 Januari 2026.

## 5. ID, status, dan angka operasional

- ID adalah primary key numerik database; kode tampilan tidak menggantikan ID.
- Status aktif menggunakan `1`, nonaktif menggunakan `0` pada field status.
- Stok `0` berarti tidak ada unit tersisa; kuantitas transaksi `0` berarti tidak ada unit (tetapi transaksi/IN/OUT yang sah tetap divalidasi agar jumlahnya positif).
- Tarif/diskon `0%` berarti tidak ada tarif/diskon yang diterapkan.
- Angka `000` pada suffix supplier batch berbeda dari ID supplier `0`: `000` hanya penanda batch tanpa supplier.

## 6. Kode pergerakan stok

Kode pergerakan menjelaskan alasan stok berubah; kode ini bukan nomor ID atau kode barang:

- `IN`: penerimaan barang dari supplier; membentuk batch baru.
- `OUT`: pengeluaran stok manual di luar penjualan pelanggan.
- `SALE`: stok keluar akibat checkout penjualan yang berhasil; alokasi mengikuti FEFO.
- `ADJUSTMENT`: koreksi berdasarkan hasil hitung fisik. Koreksi naik membutuhkan dasar modal; koreksi turun dicatat sebagai pengurangan stok.
- `EXPIRED`: pengeluaran stok karena masa kedaluwarsa.

## 7. Kapan kode dibuat?

1. CLI/Web GUI meminta data bisnis, bukan kode.
2. Backend Bash menyimpan row sementara yang unik dalam transaksi database.
3. Database menetapkan ID.
4. Backend membentuk kode final dari ID dan tanggal row tersebut, dalam transaksi yang sama.
5. Respons mengembalikan kode final. Kode tidak berubah saat nama barang/supplier diedit.

## 8. Pembaruan database

v6.1 hanya menyelaraskan format tampilan nilai kode kosong dan memperluas Petunjuk. Tidak ada perubahan skema atau data database dari v6.0. Untuk perubahan presentasi ini, cukup perbarui source dan deploy Web GUI; jangan jalankan migrasi atau reset database.
