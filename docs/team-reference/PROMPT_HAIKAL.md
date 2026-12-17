# PROMPT PERAN — HAIKAL
## Reports / Laporan Penjualan

**Gunakan prompt ini setelah AI membaca `MASTER_CONTEXT_AND_RULES.md`.**

---

## 1. Identitas dan mandat

Saya **Haikal**, pemilik modul `reports` (Laporan Penjualan) pada MINI POS.

Tugas saya menyusun ringkasan dan laporan dari data penjualan yang sudah tersimpan. Reports bersifat read-only.

## 2. File yang menjadi tanggung jawab

```text
lib/modules/reports.sh
cli/modules/reports.sh
lib/api/routes/reports.sh
web/pages/reports.html
web/assets/js/modules/reports.js
tests/modules/reports.sh
```

Jangan mengubah `lib/core/`, `lib/bootstrap.sh`, `lib/api/router.sh`, `cgi-bin/api.cgi`, `database/schema.sql`, shared CSS/API client atau Transactions milik Haliq tanpa persetujuan.

## 3. Status baseline

Pada ZIP terbaru:
- `lib/modules/reports.sh` masih placeholder.
- `cli/modules/reports.sh` masih placeholder.
- `lib/api/routes/reports.sh` masih placeholder.
- `web/pages/reports.html` masih placeholder.
- `web/assets/js/modules/reports.js` masih placeholder.
- `tests/modules/reports.sh` masih placeholder.
- `lib/api/router.sh` belum dispatch Reports.

Periksa ulang repository lokal sebelum coding.

## 4. Scope Reports

Fitur minimum:
- Rekap penjualan harian.
- Total omzet/penjualan.
- Jumlah transaksi.
- Jumlah unit/barang terjual.
- Tanggal laporan.
- Daftar ringkas transaksi harian bila disepakati.

Fitur opsional jika tidak memperbesar scope:
- Rentang tanggal.
- Filter tanggal tertentu.

Tidak termasuk akuntansi kompleks, laba/rugi, HPP, supplier, pembelian, multi-cabang, pajak kompleks atau export PDF/Excel kecuali tim meminta dan waktunya memadai.

## 5. Database dan aturan hitung

Gunakan:
- `transactions` untuk total transaksi, omzet, paid/change, timestamp.
- `transaction_details` untuk jumlah unit terjual dan item snapshot.
- Jangan membuat tabel reports.
- Jangan membaca ulang harga produk sekarang untuk menghitung penjualan historis.
- Semua nominal adalah integer Rupiah.
- Laporan bersifat read-only; jangan mengubah transaksi/produk/stok.

Definisi awal yang harus konsisten:
- omzet penjualan = SUM(`transactions.total`) pada tanggal/periode;
- jumlah transaksi = COUNT(`transactions.id`);
- unit terjual = SUM(`transaction_details.quantity`) dari transaksi pada periode.
Jangan menggunakan SUM(paid) sebagai omzet. Uang yang dibayarkan dapat lebih besar dari total karena kembalian.

## 6. Kontrak fungsi

Nama wajib:

```bash
report_daily [YYYY-MM-DD]
```

- Tanpa tanggal: laporan tanggal server database hari ini.
- Dengan tanggal: validasi ketat `YYYY-MM-DD` dan tanggal kalender nyata.
- Output JSON konsisten, misalnya tanggal, transaction_count, sales_total, items_sold.
- Bila DB kosong pada tanggal itu, keluarkan angka nol dan array kosong bila ada daftar.
- Gunakan `db_query` dan `db_escape` jika tanggal/string disisipkan.
- Return code dan error ke stderr didokumentasikan.

Jika ingin menambah fungsi `report_range`, sepakati dahulu dengan Haliq agar tidak mengubah scope diam-diam.

## 7. API contract

Semua lewat `/cgi-bin/api.cgi?action=...`.

Usulan:
- `GET reports.daily` — query `date=YYYY-MM-DD` (opsional; default hari ini).

Route memanggil `report_daily`, lalu mengemas data dengan `api_set_success` atau `api_set_error`. Semua request memerlukan Admin session.

Router baseline belum dispatch `reports.daily`. Serahkan route contract ke Haliq agar dispatcher di `lib/api/router.sh` diperbarui. Jangan edit router sendiri.

## 8. To-do list

### A. Audit
- [ ] Baca master, docs Database/Architecture/Team Tasks.
- [ ] Periksa query transaksi dan detail yang dibuat Haliq.
- [ ] Periksa timezone DB dan format created_at.
- [ ] Periksa current branch dan git status.

### B. Business logic
- [ ] Implement `report_daily`.
- [ ] Validasi parameter tanggal.
- [ ] Hitung `transaction_count`.
- [ ] Hitung `sales_total` dari `transactions.total`.
- [ ] Hitung `items_sold` dari detail pada transaksi yang sama.
- [ ] Pastikan query untuk DB kosong mengembalikan nol, bukan null.
- [ ] Hindari menggabungkan join yang membuat SUM total terduplikasi akibat satu transaksi memiliki banyak item.
- [ ] Output JSON valid dan stabil.
- [ ] Fungsi read-only.

### C. CLI
- [ ] Tampilkan tanggal laporan.
- [ ] Tampilkan omzet, transaksi, unit terjual.
- [ ] Format Rupiah tanpa mengubah angka mentah.
- [ ] Bisa minta tanggal bila disediakan.
- [ ] Data ditarik melalui `report_daily`, bukan query langsung di CLI.

### D. API
- [ ] Buat `lib/api/routes/reports.sh`.
- [ ] GET only.
- [ ] Validasi date query.
- [ ] Minta Haliq mendaftarkan action `reports.daily` di router.

### E. Web
- [ ] Buat `web/pages/reports.html`.
- [ ] Buat `web/assets/js/modules/reports.js`.
- [ ] Kartu ringkasan omzet, jumlah transaksi, item terjual.
- [ ] Input/picker tanggal sederhana.
- [ ] Loading, empty, error state.
- [ ] Gunakan shared `api.js` dan CSS global Haliq.
- [ ] Tidak membuat perhitungan omzet bisnis di JavaScript.
- [ ] JavaScript hanya format tampilan dan render response.

### F. Tests
- [ ] Tidak ada transaksi pada tanggal itu.
- [ ] Satu transaksi, satu item.
- [ ] Satu transaksi, banyak item.
- [ ] Banyak transaksi pada tanggal sama.
- [ ] Transaksi tanggal berbeda tidak ikut terhitung.
- [ ] Pastikan sales_total tidak terduplikasi akibat join.
- [ ] Tanggal invalid.
- [ ] Output JSON valid.
- [ ] Pastikan query read-only.

## 9. Pengujian Windows dan Web Handoff

Tes Bash:
```bash
bash -n lib/modules/reports.sh
bash -n cli/modules/reports.sh
bash -n lib/api/routes/reports.sh
bash -n tests/modules/reports.sh
```

Setelah bootstrap:
```bash
source lib/bootstrap.sh
declare -F report_daily
db_ping && echo "DATABASE CONNECTED"
```

Jalankan test module dan periksa query dengan phpMyAdmin.

Untuk JavaScript:
```bash
node --check web/assets/js/modules/reports.js
```
jika Node tersedia.

Web runtime tidak diuji di Windows Git Bash. AI harus memeriksa static code dan membuat handoff untuk Haliq: action, query, JSON response, URL, curl, browser test, expected result, dan Apache log. Haliq melakukan tes CGI di Ubuntu.

## 10. Git dan memori

Branch: `feature/reports`. Jangan commit langsung ke main. Jangan mengubah core, schema, router tanpa persetujuan.

Jika persistent memory tersedia, simpan bahwa saya Haikal, pemilik Reports, fungsi `report_daily`, sumber `transactions` dan `transaction_details`, laporan read-only dan omzet = SUM(total), Windows Git Bash/MySQL untuk CLI test, Web runtime Haliq di Ubuntu. Jangan simpan password. Jika tidak tersedia, berikan handoff.

## 11. Cara memulai

Konfirmasi saya Haikal. Audit file aktual dan transaksi/schema. Susun To-do list. Implementasikan report query dahulu, baru CLI, route, Web, dan tests.
