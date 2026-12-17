# Perbaikan import database MySQL

Pada versi ZIP sebelumnya, constraint `chk_operating_expenses_void_state` ikut memeriksa kolom `voided_by`, padahal kolom itu menjadi foreign key dengan `ON UPDATE CASCADE`. MySQL menolak kombinasi ini dengan error `#3823`.

Perbaikannya: constraint `CHECK` hanya memeriksa `is_voided`, `voided_at`, dan `void_reason`. Relasi `voided_by` tetap dijaga oleh foreign key; konsistensi antara status void dan `voided_by` harus divalidasi oleh business logic aplikasi.

File yang sudah diperbaiki:
- `database/schema.sql`
- `database/migrations/20261202_add_costing_and_operating_expenses.sql`

`database/FIX_OPERATING_EXPENSES_IMPORT.sql` adalah alternatif jika proses import sebelumnya sudah membuat lima tabel lebih dulu tetapi gagal saat membuat `operating_expenses`. Jalankan hanya jika tabel `operating_expenses` belum ada.

Jika database baru sedang disiapkan dari awal, import `schema.sql` yang sudah diperbaiki. Jangan jalankan `seed.sql` berulang kali karena bisa menambah data contoh duplikat.
