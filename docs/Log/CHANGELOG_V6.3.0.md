# MINI POS v6.3.0 — Perapian prompt pembayaran CLI

- Setelah `TOTAL DIBAYAR`, CLI langsung meminta `Uang diterima (Rupiah):`.
- Menghilangkan heading pembayaran, pengulangan nilai total, dan pengumuman batas percobaan sebelum input.
- Peringatan hanya ditampilkan ketika nominal tidak valid atau pembayaran kurang.
- Pesan peringatan menunjukkan hitungan percobaan, misalnya `Percobaan gagal 1/3`.
- Enter kosong tetap membatalkan transaksi dengan aman.
- Tidak ada perubahan business logic database atau skema database.
