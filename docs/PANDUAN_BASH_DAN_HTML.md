# Panduan Bash untuk MINI POS dan Hubungan Bash dengan HTML

## 1. Bentuk dasar file Bash

File program Bash menggunakan shebang berikut pada baris pertama:

```bash
#!/bin/bash
```

Contoh program sederhana:

```bash
#!/bin/bash
clear
echo "Selamat datang $USER"
echo "Shell yang digunakan adalah $SHELL"
echo "Sekarang pukul $(date +%T)"
echo "Tanggal $(date +%d-%m-%Y)"
echo "Direktori aktif: $(pwd)"
```

Di Bash, `$(perintah)` menjalankan perintah dan memasukkan hasilnya ke dalam teks. Bentuk ini lebih mudah dibaca daripada backtick lama.

## 2. Percabangan `if`, `then`, `else`, `fi`

```bash
#!/bin/bash
if grep -q "root" /etc/passwd; then
    echo "Di sini ada user bernama root"
else
    echo "User tersebut tidak ada"
fi
```

Opsi `-q` membuat `grep` hanya memberikan status berhasil/gagal tanpa mencetak baris yang ditemukan. Bentuk `if ...; then` dapat ditulis satu baris atau beberapa baris.

## 3. Variabel dan penggantian teks

```bash
#!/bin/bash
data="halo ini bejo"
sdata="${data#*lo}"
tdata="${data%be*}"
echo "$sdata"
echo "$tdata"
```

- `${data#pola}` menghapus bagian paling pendek yang cocok dari sebelah kiri.
- `${data%pola}` menghapus bagian paling pendek yang cocok dari sebelah kanan.
- Penulisan variabel sebaiknya selalu diberi tanda kutip saat digunakan: `"$data"`.

## 4. Fungsi

Kedua bentuk fungsi berikut sah dalam Bash:

```bash
function cetak_selamat {
    echo "Selamat Datang"
    echo "Di Shell Programming"
}

cetak_selamat
```

Atau:

```bash
cetak_selamat() {
    echo "Selamat Datang"
    echo "Di Shell Programming"
}

cetak_selamat
```

Repository MINI POS menggunakan bentuk `nama_fungsi() { ... }` agar ringkas dan konsisten.

## 5. Input dan operasi aritmetika

`read --p` bukan opsi yang benar. Gunakan `read -r -p`. Validasi input sebelum perhitungan agar teks tidak masuk ke ekspresi aritmetika.

```bash
#!/bin/bash
read -r -p "Masukkan angka pertama: " data1
read -r -p "Masukkan angka kedua: " data2

if [[ ! "$data1" =~ ^-?[0-9]+$ || ! "$data2" =~ ^-?[0-9]+$ ]]; then
    echo "Input harus berupa bilangan bulat."
    exit 1
fi

hasil=$((data1 - data2))
echo "Hasil dari $data1 - $data2 adalah $hasil"
unset data1 data2 hasil
```

Bash menggunakan integer bertanda dengan rentang yang bergantung pada platform. Untuk harga, stok, dan total MINI POS, perhitungan utama dilakukan oleh MySQL/MariaDB dan divalidasi di business module agar tidak terjadi ketidaksamaan angka antara CLI dan browser.

## 6. Menghasilkan HTML dari Bash (konsep heredoc)

Bash bukan HTML. Bash dapat **menghasilkan teks HTML** dengan `cat <<EOF`. Ini mirip latihan fungsi informasi sistem, tetapi browser membutuhkan header HTTP ketika file Bash tersebut dijalankan sebagai CGI.

Contoh CGI sederhana:

```bash
#!/bin/bash
TITEL="Informasi Sistem $HOSTNAME"
SAAT_INI="$(date '+%d-%m-%Y %T %Z')"

info_uptime() {
    printf '<h2>Informasi uptime</h2>\n'
    printf '<pre>'
    uptime
    printf '</pre>\n'
}

# Header CGI harus dipisahkan dari body dengan satu baris kosong.
printf 'Content-Type: text/html; charset=utf-8\r\n\r\n'

cat <<EOF_HTML
<!doctype html>
<html lang="id">
<head>
  <meta charset="utf-8">
  <title>${TITEL}</title>
</head>
<body>
  <h1>${TITEL}</h1>
  <p>Sistem diperbarui oleh ${USER} pada ${SAAT_INI}</p>
  $(info_uptime)
</body>
</html>
EOF_HTML
```

`EOF_HTML` adalah penanda akhir heredoc; namanya boleh diganti asalkan sama pada awal dan akhir. Selama delimiter tidak dikutip, variabel dan `$(fungsi)` akan dievaluasi oleh Bash.

## 7. Apakah Web MINI POS sama dengan latihan HTML Bash?

Konsep dasarnya berhubungan, tetapi implementasi aplikasi sengaja dipisahkan sesuai arsitektur proyek:

```text
Browser
  ├── HTML/CSS/JavaScript statis dari folder web/
  └── Request JSON ke /cgi-bin/api.cgi
                            └── Bash -> business module -> MySQL
```

- `web/*.html` adalah kerangka antarmuka yang langsung dibaca browser.
- `web/assets/css/style.css` mengatur Clear Liquid Glass, tema, layout, dan responsivitas.
- `web/assets/js/*.js` menangani klik, form, tampilan tabel, dan request API. JavaScript **tidak** menentukan harga atau menyimpan transaksi sendiri.
- `cgi-bin/api.cgi` adalah Bash CGI yang mengeluarkan respons JSON, bukan halaman HTML. Route API memanggil fungsi Bash yang sama dengan CLI.

Jadi, aplikasi tidak perlu membuat ulang seluruh HTML melalui `cat <<EOF` pada setiap request. Contoh heredoc di atas tetap benar sebagai latihan dasar output HTML dari Bash, sedangkan MINI POS menggunakan Bash CGI sebagai API agar tampilan dan aturan bisnis tetap terpisah.

## 8. Aturan penamaan file pada repository

Nama file menggunakan `snake_case` dan nama modul sesuai kontrak tim, misalnya:

- `lib/modules/products.sh`
- `lib/modules/inventory.sh`
- `lib/modules/transactions.sh`
- `lib/modules/history.sh`
- `lib/modules/reports.sh`
- `lib/modules/dashboard.sh`

Jangan membuat variasi seperti `barang.sh`, `stok.sh`, `stock.sh`, `transaksi.sh`, atau `laporan.sh`, karena API, bootstrap, CLI, dan anggota tim menggunakan nama teknis yang sama. Judul tampilan untuk pengguna boleh berbahasa Indonesia, misalnya “Pengelolaan Stok” dan “Riwayat Transaksi”.
