# Perbaikan hak akses MySQL untuk MINI POS v2

## Gejala

Jika operasi `OUT` atau checkout gagal dengan pesan seperti:

```text
ERROR 1044 (42000): Access denied for user 'mini_pos_app'@'localhost' to database 'mini_pos'
```

sementara stok masuk (IN) berhasil, penyebab umumnya adalah akun aplikasi yang sedang dipakai tidak memiliki hak `CREATE TEMPORARY TABLES`, atau hak tersebut diberikan ke host akun yang berbeda.

MINI POS memakai temporary table saat FEFO, pengurangan batch, dan checkout. Karena itu hak tersebut wajib tersedia.

## Perbaikan (tanpa menghapus/migrasi data)

1. Buka phpMyAdmin sebagai administrator/root.
2. Pilih tab SQL pada level server.
3. Jalankan:

```sql
GRANT SELECT, INSERT, UPDATE, CREATE TEMPORARY TABLES
ON mini_pos.* TO 'mini_pos_app'@'localhost';
FLUSH PRIVILEGES;
```

Log yang dilaporkan menunjukkan MySQL mengenali koneksi sebagai `mini_pos_app`@`localhost`, jadi grant `@localhost` adalah yang paling penting.

Jika konfigurasi aplikasi menggunakan `host=127.0.0.1`, dan akun tersebut tersedia, tambahkan juga:

```sql
GRANT SELECT, INSERT, UPDATE, CREATE TEMPORARY TABLES
ON mini_pos.* TO 'mini_pos_app'@'127.0.0.1';
FLUSH PRIVILEGES;
```

Jangan menjalankan `CREATE USER` atau `ALTER USER` jika akun sudah tersedia dan password koneksi saat ini benar. GRANT di atas tidak mengubah password atau data.

## Verifikasi host dan hak akses

Masuk melalui Git Bash:

```bash
mysql --defaults-extra-file="$PWD/config/database.conf" -e "SELECT CURRENT_USER(), DATABASE(); SHOW GRANTS;"
```

Pastikan `CURRENT_USER()` menunjukkan akun yang diberi grant, misalnya `mini_pos_app@localhost`, dan grant mencakup `CREATE TEMPORARY TABLES` pada `mini_pos`.

Uji temporary table tanpa mengubah data permanen:

```bash
mysql --defaults-extra-file="$PWD/config/database.conf" mini_pos -e "CREATE TEMPORARY TABLE _mini_pos_permission_test (id INT); DROP TEMPORARY TABLE _mini_pos_permission_test; SELECT 'TEMP_TABLE_OK' AS result;"
```

Jika tampil `TEMP_TABLE_OK`, hak akses untuk alur OUT dan checkout sudah tersedia.

## Keamanan

Gunakan akun administrator hanya untuk memberikan GRANT. Aplikasi sehari-hari tetap menggunakan `mini_pos_app`. Jangan memberi `ALL PRIVILEGES` atau memakai akun `root` di `config/database.conf`.
