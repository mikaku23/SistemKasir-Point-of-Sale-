# Changelog v3.0 — Financial Summary

## Ringkasan
- Laporan CLI dan Web diubah menjadi kesimpulan-first.
- Web hanya menampilkan kesimpulan saat halaman pertama dibuka; seluruh rincian disembunyikan hingga tombol Detail diklik.
- CLI menampilkan kesimpulan terlebih dahulu dan menyediakan pilihan untuk membuka rincian batch/pajak/promo.
- Menambahkan metrik modal awal seluruh batch sepanjang riwayat, modal batch yang diterima pada periode, jumlah batch/unit diterima, jumlah unit terjual, saldo unit dan nilai persediaan saat ini.
- Batch detail menambahkan harga akhir rata-rata untuk batch yang terjual dan total ringkasan modal awal, unit terjual, serta nilai batch tersisa.
- Kesimpulan laba bersih operasional hanya ditampilkan sebagai final bila HPP dan rekonsiliasi batch lengkap.
- Dokumentasi membedakan modal batch, HPP unit terjual, nilai persediaan tersisa, PPN, omzet, laba kotor, dan hasil operasional agar tidak terjadi pengurangan modal ganda.
- Format UI report ditata ulang untuk desktop dan mobile dengan komponen Clear Liquid Glass.

## Rumus utama
- Penjualan bersih = harga akhir snapshot setelah promo × qty terjual (sebelum PPN).
- HPP = modal aktual batch yang dialokasikan FEFO untuk unit terjual.
- Laba kotor = penjualan bersih − HPP.
- Laba bersih operasional tercatat = laba kotor − OUT manual − expired − adjustment turun − beban operasional.
- Modal batch yang belum terjual tetap dicatat sebagai persediaan/aset; modal seluruh batch tidak dibebankan sekaligus.
- PPN dipisahkan dari pendapatan toko.

## Database
Tidak ada migration baru. v3.0 hanya menambahkan field output laporan yang dihitung dari tabel v2.2.3 yang sudah ada.
