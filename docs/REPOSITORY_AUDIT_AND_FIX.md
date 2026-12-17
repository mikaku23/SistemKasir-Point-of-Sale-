# Audit dan revisi MINI POS v2

## Basis dan arsitektur

Paket v2 dibangun dari arsip terbaru `apk kasir after v1.zip` serta daftar masalah terminal yang dilampirkan. Arsitektur tetap: Bash sebagai pusat business logic, MySQL/MariaDB, CLI `bin/pos.sh`, Web HTML/CSS/JS, dan Apache CGI.

## Temuan utama dari sesi testing CLI

- Formatter Products menganggap `is_active` hanya berupa angka `1/0`; hasil JSON boolean `true/false` salah ditampilkan sebagai Nonaktif. Formatter kini menangani integer dan boolean. Produk baru selalu aktif.
- Produk soft-delete tetap disimpan; daftar aktif dan nonaktif dipisah; pemulihan disediakan. Soft-delete ditolak ketika masih ada stok untuk menghindari stok tanpa produk aktif.
- Sistem stok lama hanya menggunakan saldo agregat dan tidak dapat mengalokasikan tanggal kedaluwarsa/HPP berdasarkan batch. V2 menambah `inventory_batches` dan `stock_movement_batch_details`.
- Alur IN/OUT/ADJUSTMENT kini memakai batch, biaya/unit, total biaya batch, expiry, validasi saldo produk terhadap saldo batch, serta audit detail.
- FEFO mengeluarkan batch ber-expiry paling awal; sisa batch yang tanggalnya sudah lewat dikeluarkan otomatis sebagai `EXPIRED`.
- Saldo stok lama setelah upgrade harus diberi nilai pembuka secara eksplisit; sistem tidak menebak HPP dari harga jual/harga pembelian terakhir.
- Transaksi menghitung promo, PPN, total, stok dan HPP dari server. Pembaruan stok, detail transaksi, movement SALE dan alokasi batch dilakukan dalam satu transaksi DB atomik.
- History dan Reports menampilkan snapshot promo, tarif dan nominal PPN; laporan memisahkan uang PPN dari omzet.
- CGI entrypoint diberi permission executable.

## Perubahan modul

- Products: normalisasi status, soft delete dan restore; harga asli/harga akhir/promo.
- Inventory: batch receipt, FEFO, HPP weighted-average summary, expired sweep, opening valuation, movement audit.
- Transactions: submenu PPN, promo per product, masa aktif promo, cart quote, server-side checkout, immutable snapshots.
- History: filter dan detail invoice dengan harga/promo/PPN/HPP saat transaksi.
- Reports: subtotal bersih, diskon, PPN per tarif, pembayaran, HPP, laba kotor, beban, dan inventory loss.
- Web: forms and tables use the shared design tokens; UI actions call authenticated CGI routes; frontend does not compute trusted amounts.

## Pengujian yang dijalankan

- `bash tests/smoke.sh`: lulus dengan database mock, termasuk Core/Auth/Session, Products, Inventory, Transactions, History, Reports, Dashboard, API router/routes, CGI, API client dan UI Inventory checks.
- `bash -n` semua skrip Bash/CGI: lulus.
- `node --check` seluruh file JavaScript Web: lulus.
- Permission `cgi-bin/api.cgi`, `bin/pos.sh`, `bin/setup.sh`, dan `bin/expire-stock.sh`: executable pada arsip hasil.

## Batas verifikasi

Lingkungan perakitan tidak mempunyai server MySQL/MariaDB dan Apache aktif. Karena itu, live SQL transaction/rollback, import migration pada DB pengguna, dan browser end-to-end Apache CGI belum diklaim lulus. Jalankan checklist README pada database testing dan Ubuntu sebelum produksi.

## Keamanan

Arsip sumber memuat konfigurasi database lokal. `config/database.conf` dikeluarkan dari paket dan `config/database.conf.example` hanya berisi placeholder. Ganti/rotasi password akun database yang pernah berada di arsip sumber.
