# MINI POS v3.0 — Kesimpulan Keuangan dan Rincian Batch

## 1. Tujuan tampilan

Laporan v3.0 menggunakan pola **ringkasan terlebih dahulu, rincian bila diminta**.

- Saat halaman Laporan Keuangan dibuka, yang terlihat hanya periode, kesimpulan, angka utama, modal batch, stok terjual/tersisa, dan rumus inti.
- Tombol **Lihat Detail Laporan** membuka grafik harian, produk terlaris, seluruh batch yang relevan, alokasi FEFO, promo, pajak, beban stok non-penjualan, serta status rekonsiliasi.
- Tombol **Tutup Detail** mengembalikan halaman ke ringkasan.
- CLI menampilkan kesimpulan lebih dahulu. Pengguna dapat memilih `y` untuk rincian batch, produk, promo, dan PPN.

## 2. Istilah keuangan

| Istilah | Definisi |
|---|---|
| Penjualan sebelum promo | Jumlah harga asli snapshot × jumlah terjual. |
| Potongan promo | Nilai diskon yang benar-benar diterapkan ketika checkout. |
| Penjualan bersih / omzet | Penjualan sebelum promo dikurangi potongan. Nilai sebelum PPN. |
| PPN dipungut | Pajak yang dibayar pembeli. Ditampilkan terpisah dan bukan omzet/laba toko. |
| Total tagihan | Penjualan bersih + PPN. |
| Modal semua batch | Akumulasi modal awal seluruh batch yang pernah tercatat (`quantity_received × unit_cost`). Ditampilkan sebagai informasi investasi/pembelian stok, bukan beban periode. |
| Modal batch masuk periode | Akumulasi modal batch yang diterima dalam rentang tanggal yang dipilih. |
| HPP barang terjual | Modal aktual batch yang dialokasikan pada unit yang benar-benar terjual. |
| Laba kotor | Penjualan bersih − HPP barang terjual. |
| Beban stok non-penjualan | Nilai modal OUT manual + stok expired + koreksi stok turun pada periode. |
| Beban operasional | Beban aktif yang dicatat pada modul beban operasional. |
| Laba bersih operasional tercatat | Laba kotor − beban stok non-penjualan − beban operasional yang tercatat. Ini hasil manajerial dari biaya yang direkam, bukan laporan pajak/audit lengkap. |
| Stok tersisa saat ini | Unit dari batch yang masih valid pada saat laporan dibuka. Ini adalah kuantitas persediaan saat ini, bukan jumlah pada akhir periode lampau. |
| Nilai modal stok tersisa | Sisa batch valid × modal per unit masing-masing batch. Ini aset persediaan, bukan beban yang langsung mengurangi laba. |

## 3. Rumus yang digunakan

### Ringkasan penjualan

```text
Penjualan sebelum promo = Σ (harga asli snapshot × qty terjual)
Potongan promo          = Σ diskon snapshot aktual
Penjualan bersih        = penjualan sebelum promo − potongan promo
PPN                     = penjualan bersih × tarif PPN snapshot
Total tagihan            = penjualan bersih + PPN
```

Rupiah PPN tidak dimasukkan ke omzet atau laba toko. Perubahan tarif PPN tidak mengubah transaksi lampau karena transaksi menyimpan snapshot persentase dan nominal.

### Keuntungan setiap batch

```text
Modal awal batch       = qty diterima × modal/unit batch
Penjualan asli batch   = qty dari batch yang terjual × harga asli snapshot
Potongan promo batch   = qty dari batch × (harga asli snapshot − harga akhir snapshot)
Hasil penjualan batch  = qty dari batch × harga akhir snapshot
HPP batch terjual      = jumlah biaya batch aktual dari alokasi FEFO
Laba kotor batch       = hasil penjualan batch − HPP batch terjual
Nilai stok batch sisa  = qty batch tersisa × modal/unit batch
```

`harga akhir snapshot` sudah memperhitungkan promo. PPN tidak ditambahkan ke hasil penjualan batch karena PPN bukan pendapatan toko.

### Laba kotor dan laba bersih operasional

```text
HPP barang terjual = Σ HPP batch yang dialokasikan untuk SALE
Laba kotor         = penjualan bersih − HPP barang terjual
Beban stok non-penjualan = biaya OUT + biaya EXPIRED + biaya ADJUSTMENT turun
Laba bersih operasional tercatat = laba kotor − beban stok non-penjualan − beban operasional
```

Penjualan `SALE` **tidak** dikurangkan lagi sebagai biaya OUT. HPP penjualan sudah dikurangkan dalam rumus laba kotor, sehingga tidak ada penghitungan ganda.

## 4. Mengapa modal semua batch tidak dikurangkan sekaligus?

Misalnya satu batch berisi 50 unit dengan modal Rp25.000/unit:

- Modal awal batch: 50 × Rp25.000 = Rp1.250.000.
- Terjual 20 unit dengan harga akhir setelah promo Rp50.000/unit: hasil penjualan Rp1.000.000.
- HPP untuk 20 unit yang terjual: 20 × Rp25.000 = Rp500.000.
- Laba kotor batch: Rp1.000.000 − Rp500.000 = Rp500.000.
- Stok tersisa 30 unit: 30 × Rp25.000 = Rp750.000 sebagai nilai persediaan.

Jika seluruh modal awal Rp1.250.000 dikurangkan dari hasil penjualan periode itu, biaya untuk 30 unit yang belum terjual ikut dibebankan. Itu membuat keuntungan periode menjadi salah. Karena itu laporan tetap menampilkan modal awal seluruh batch untuk transparansi, tetapi hanya modal unit yang terjual yang menjadi HPP.

## 5. Rekonsiliasi

Laporan menjumlahkan alokasi batch dan membandingkannya dengan snapshot transaksi:

1. Penjualan bersih semua batch harus sama dengan omzet bersih periode.
2. HPP semua batch harus sama dengan HPP transaksi.
3. Laba kotor semua batch harus sama dengan laba kotor ringkasan.

Jika salah satu syarat tidak terpenuhi atau ada snapshot biaya/alokasi yang hilang, kesimpulan laba ditandai **Belum lengkap**. Sistem tidak boleh mengubah HPP yang tidak diketahui menjadi nol.

## 6. Batas periode

- Transaksi, penerimaan batch, OUT, expired, adjustment, dan beban operasional memakai tanggal aktivitas pada rentang yang dipilih.
- Modal semua batch adalah akumulasi seluruh batch pada database, tidak dibatasi periode.
- Stok tersisa dan nilai persediaan adalah saldo saat ini ketika laporan dihitung, bukan saldo historis pada tanggal akhir periode.

## 7. Perubahan database

v3.0 hanya memperluas data JSON read-only untuk kebutuhan laporan dan mengubah presentasi CLI/Web. Tidak ada perubahan tabel, kolom, indeks, atau migration. Database v2.2.3 yang sudah digunakan tetap dipakai; **jangan jalankan schema.sql atau migration lagi hanya untuk memasang v3.0**.
