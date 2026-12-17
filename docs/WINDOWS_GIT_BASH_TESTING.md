# Pengujian Session di Windows Git Bash dan Ubuntu

## Mengapa pemeriksaan permission berbeda?

Linux menggunakan permission POSIX yang dapat diperiksa dengan `stat` sebagai mode `700` untuk direktori session dan `600` untuk file session. Implementasi MINI POS tetap menerapkan dan memverifikasi kedua mode tersebut pada Linux; kegagalan menerapkan mode akan menggagalkan pembuatan session.

Git Bash berjalan di atas Windows/NTFS. Hak akses sebenarnya diatur oleh NTFS ACL dan tampilan mode POSIX yang dikeluarkan `stat`/`chmod` tidak selalu identik dengan mode Linux. Karena itu smoke test Git Bash tidak boleh gagal hanya karena `stat` tidak melaporkan `700`/`600`. Ia tetap menguji bahwa direktori dan file session dibuat, session dapat dibaca, session kedaluwarsa dibersihkan, session yang dihancurkan tidak dapat dibaca, dan symlink tidak diterima (bila pembuatan symlink diizinkan oleh Windows).

## Perintah Windows Git Bash

```bash
bash tests/smoke.sh
```

Baris berikut di Windows merupakan status yang diharapkan, bukan kegagalan:

```text
SKIP: NTFS ACL menggantikan pemeriksaan mode POSIX 700/600 pada Git Bash.
```

## Perintah Ubuntu

```bash
bash tests/smoke.sh
stat -c '%a %n' storage/sessions
```

Di Ubuntu, direktori session harus `700`. File `.session` yang dibuat juga harus `600`.

Untuk deployment Web/Apache, jalankan service di Linux dan pastikan direktori `storage/sessions` dimiliki user Apache yang menjalankan CGI, dengan mode `700`. Pemeriksaan Windows Git Bash bukan pengganti audit NTFS ACL atau pengujian permission deployment Linux.
