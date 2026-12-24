<div align="center">

# 🛒 MINI MART
### Point of Sale Administration System

![Version](https://img.shields.io/badge/version-6.7.1-2563EB?style=for-the-badge)
![Backend](https://img.shields.io/badge/backend-Bash-4EAA25?style=for-the-badge&logo=gnubash&logoColor=white)
![Database](https://img.shields.io/badge/database-MySQL%20%7C%20MariaDB-4479A1?style=for-the-badge&logo=mysql&logoColor=white)
![Web](https://img.shields.io/badge/web-Apache%20CGI-D22128?style=for-the-badge&logo=apache&logoColor=white)

**Satu sistem kasir, dua antarmuka, satu sumber business logic.**

Aplikasi administrasi penjualan dan persediaan untuk minimarket atau toko kecil.
Dapat digunakan melalui terminal (**CLI**) maupun browser (**Web GUI**) dengan backend Bash dan database MySQL/MariaDB yang sama.

</div>

---

## 🧭 Navigasi

<details open>
<summary><strong>Lihat daftar isi</strong></summary>

- [Gambaran umum](#-gambaran-umum)
- [Fitur utama](#-fitur-utama)
- [Arsitektur aplikasi](#-arsitektur-aplikasi)
- [Teknologi dan persyaratan](#-teknologi-dan-persyaratan)
- [Struktur proyek](#-struktur-proyek)
- [Menjalankan CLI](#-menjalankan-cli)
- [Menjalankan Web GUI dengan Apache](#-menjalankan-web-gui-dengan-apache)
- [Konfigurasi database](#-konfigurasi-database)
- [Konsep dan aturan bisnis](#-konsep-dan-aturan-bisnis)
- [Pengujian](#-pengujian)
- [Pemecahan masalah](#-pemecahan-masalah)
- [Dokumentasi tambahan](#-dokumentasi-tambahan)

</details>

## 🧩 Gambaran umum

MINI MART dirancang dengan prinsip **shared backend**. CLI dan Web GUI tidak memiliki dua implementasi aturan bisnis yang terpisah. Keduanya menggunakan fungsi Bash dan database yang sama.

| Bagian | Teknologi | Tanggung jawab |
|---|---|---|
| CLI | Bash | Menu, input, dan output terminal |
| Web GUI | HTML, CSS, JavaScript | Tampilan dan interaksi browser |
| API Web | Bash CGI | Menerima request dari browser dan memanggil backend |
| Business logic | Bash | Validasi, transaksi, stok, promo, HPP, dan laporan |
| Database | MySQL/MariaDB | Menyimpan data aplikasi secara permanen |
| Web server | Apache 2.4 | Menyajikan halaman Web dan menjalankan CGI |

> **Catatan nama database:** nama database internal tetap `mini_pos` untuk menjaga kompatibilitas. Nama aplikasi yang ditampilkan kepada pengguna adalah **MINI MART**.

## ✨ Fitur utama

- **Manajemen barang:** data barang, harga, status aktif, pencarian, dan pemulihan barang nonaktif.
- **Pengelolaan persediaan:** stok masuk (IN), stok keluar (OUT), penyesuaian stok, batch, dan riwayat pergerakan.
- **Supplier:** data pemasok, penerimaan barang, dan penelusuran asal batch.
- **Transaksi penjualan:** keranjang, promo, PPN, pembayaran, kembalian, dan struk.
- **Riwayat transaksi:** invoice dan detail barang yang tersimpan pada saat transaksi.
- **Laporan keuangan:** penjualan bersih, HPP, laba kotor, beban operasional, serta beban stok non-penjualan.
- **CLI dan Web GUI:** data dan aturan bisnis yang sama dapat digunakan dari dua antarmuka.
- **Tema Web:** Light/Dark dan layout responsif.

## 🏗️ Arsitektur aplikasi

```mermaid
flowchart TB
    CLI[Terminal / CLI<br/>Bash] --> CORE[Shared Bash Backend]
    BROWSER[Browser] --> APACHE[Apache HTTP Server]
    APACHE --> STATIC[HTML · CSS · JavaScript]
    STATIC --> CGI[Bash CGI API<br/>cgi-bin/api.cgi]
    CGI --> CORE
    CORE --> MODULES[lib/modules/*.sh]
    MODULES --> DBADAPTER[lib/core/db.sh]
    DBADAPTER --> DB[(MySQL / MariaDB<br/>database mini_pos)]
```

**Alur Web:** browser meminta halaman ke Apache, JavaScript mengirim request ke endpoint CGI, kemudian CGI menjalankan fungsi backend Bash. Hasilnya dikirim kembali ke browser dalam format respons API.

**Alur CLI:** program CLI memanggil fungsi backend Bash secara langsung. Kedua jalur menggunakan aturan bisnis dan database yang sama.

## ⚙️ Teknologi dan persyaratan

| Komponen | Persyaratan |
|---|---|
| Sistem operasi | Ubuntu Linux untuk Web GUI; Windows dapat menjalankan CLI melalui Git Bash |
| Shell | Bash 4+ (disarankan Bash 5) |
| Database | MySQL 8.0.16+ atau MariaDB 10.5+ dengan InnoDB |
| Database client | `mysql` atau `mariadb` tersedia di `PATH` |
| JSON | `jq` |
| Password hashing | `openssl` |
| Web server | Apache 2.4 dengan modul CGI (`mod_cgid`) |
| Pemeriksaan JavaScript | Node.js (opsional, untuk pengujian) |

<details>
<summary><strong>Catatan untuk pengguna Windows</strong></summary>

- Gunakan **Git Bash** melalui terminal VS Code untuk menjalankan CLI.
- Pastikan layanan MySQL dari Laragon/XAMPP sedang berjalan.
- PowerShell bukan Bash; perintah `bash` dan script aplikasi dijalankan melalui Git Bash.
- Web GUI berbasis Bash CGI sebaiknya dijalankan di Ubuntu atau WSL2 yang memiliki Apache. VS Code Live Server dan `python -m http.server` hanya menyajikan file statis dan tidak menjalankan Bash CGI.

</details>

## 📁 Struktur proyek

```text
MINI MART/
├── bin/                         # Program utama dan utilitas operasional
│   ├── pos.sh                   # Entry point CLI
│   ├── setup.sh                 # Membuat Admin pertama
│   ├── install-ubuntu-source.sh # Memasang source ke folder proyek
│   ├── deploy-web-ubuntu.sh     # Deploy Web GUI ke Apache
│   └── expire-stock.sh          # Pemeriksaan/pembersihan stok expired
│
├── cli/                         # Antarmuka terminal
│   ├── login.sh                 # Alur login CLI
│   ├── menu.sh                  # Menu utama CLI
│   └── modules/                 # Prompt, tabel, dan tampilan tiap menu
│
├── lib/                         # Backend bersama CLI dan Web
│   ├── bootstrap.sh             # Memuat core dan business modules
│   ├── core/                    # Database, konfigurasi, validasi, auth, session
│   │   └── db.sh                # Adapter query MySQL/MariaDB
│   ├── modules/                 # Business logic barang, stok, transaksi, dll.
│   └── api/                     # Router dan handler API
│       ├── router.sh
│       └── routes/              # Endpoint API per fitur
│
├── cgi-bin/
│   └── api.cgi                  # Entry point Bash CGI untuk Apache
│
├── web/                         # Web GUI
│   ├── login.html               # Halaman login
│   ├── dashboard.html           # Shell/dashboard utama
│   ├── pages/                   # Halaman barang, stok, supplier, transaksi, laporan
│   └── assets/
│       ├── css/style.css        # Gaya visual dan responsivitas
│       └── js/                  # API client, app shell, formatter, dan modul UI
│
├── database/                    # Schema, seed, dan migration SQL
├── config/                      # Template konfigurasi aplikasi/database
├── storage/sessions/            # Sesi login Web (data runtime)
├── deploy/apache/               # Contoh konfigurasi VirtualHost Apache
├── docs/                        # Panduan teknis dan dokumentasi fitur
├── tests/                       # Unit test, mock test, dan smoke test
├── VERSION                      # Versi source aplikasi
└── README.md                    # Dokumentasi utama proyek
```

### File yang sering diedit

| Kebutuhan | Lokasi |
|---|---|
| Mengubah menu, prompt, tabel, atau tata letak teks CLI | `cli/modules/` |
| Mengubah aturan transaksi, stok, supplier, atau laporan | `lib/modules/` |
| Mengubah koneksi dan helper query SQL | `lib/core/db.sh` |
| Mengubah endpoint atau alur API Web | `lib/api/router.sh` dan `lib/api/routes/` |
| Mengubah struktur halaman Web | `web/pages/` |
| Mengubah desain, warna, jarak, dan responsivitas Web | `web/assets/css/style.css` |
| Mengubah interaksi dan pemanggilan API Web | `web/assets/js/` dan `web/assets/js/modules/` |
| Mengubah konfigurasi server Apache | `deploy/apache/` atau `/etc/apache2/sites-available/` |
| Mengubah koneksi database lokal | `config/database.conf` |

> **Penting:** `cli/` mengatur antarmuka terminal, sedangkan `lib/modules/` mengatur business logic. Hindari menyalin aturan bisnis ke JavaScript atau membuat query database terpisah di frontend.

## 💻 Menjalankan CLI

Jalankan dari direktori utama proyek:

```bash
bash bin/pos.sh
```

Jika ingin menjalankan tanpa menulis `bash`:

```bash
chmod +x bin/pos.sh
./bin/pos.sh
```

Menu utama menyediakan akses ke manajemen barang, pengelolaan stok, transaksi penjualan, riwayat transaksi, laporan keuangan, dan logout.

<details>
<summary><strong>Membuat Admin pertama</strong></summary>

Jalankan hanya jika database belum memiliki Admin aktif:

```bash
bash bin/setup.sh
```

Jangan membuat Admin baru setiap kali aplikasi dijalankan.

</details>

## 🌐 Menjalankan Web GUI dengan Apache

### Apache itu apa?

**Apache HTTP Server** adalah perangkat lunak web server. Apache menerima permintaan dari browser melalui HTTP, lalu mengirimkan file halaman seperti HTML, CSS, dan JavaScript. Pada MINI MART, Apache juga menjalankan program Bash CGI untuk menangani request API.

### 1. Instal dan aktifkan layanan

Di Ubuntu:

```bash
sudo apt update
sudo apt install -y apache2 mariadb-server mariadb-client jq openssl rsync
sudo a2enmod cgid
sudo systemctl enable --now apache2 mariadb
```

`enable --now` membuat layanan aktif saat ini dan otomatis aktif saat Ubuntu dinyalakan berikutnya.

### 2. Deploy source Web

Dari direktori utama proyek:

```bash
bash bin/deploy-web-ubuntu.sh /var/www/mini-pos
```

Script deployment menyalin source Web dan menyiapkan direktori deployment. Pertahankan konfigurasi database dan direktori sesi yang sudah ada ketika melakukan update.

### 3. Aktifkan VirtualHost Apache

Untuk konfigurasi awal (cukup satu kali), jalankan:

```bash
sudo a2enmod cgid
sudo cp /var/www/mini-pos/deploy/apache/mini-pos.conf.example \
  /etc/apache2/sites-available/mini-pos.conf
sudo a2ensite mini-pos.conf
```

Pastikan konfigurasi VirtualHost menggunakan `DocumentRoot` ke `/var/www/mini-pos/web` dan mengarahkan `/cgi-bin/` ke direktori CGI proyek sesuai isi file contoh. Tambahkan host lokal:

```bash
grep -qF 'mini-pos.local' /etc/hosts || \
  echo '127.0.0.1 mini-pos.local' | sudo tee -a /etc/hosts
```

Periksa konfigurasi dan reload Apache:

```bash
sudo apachectl configtest
sudo systemctl reload apache2
```

Jika hasil pemeriksaan `Syntax OK`, buka:

**http://mini-pos.local/login.html**

### 4. Setelah Ubuntu dimatikan dan dinyalakan kembali

Jika layanan sudah diaktifkan menggunakan `systemctl enable`, biasanya kamu cukup membuka browser. Periksa status bila GUI tidak dapat diakses:

```bash
sudo systemctl status apache2
sudo systemctl status mariadb
```

Jalankan `sudo systemctl start apache2 mariadb` hanya jika layanan belum aktif.

### 5. Memperbarui Web GUI setelah source berubah

Setelah source baru terpasang di direktori proyek:

```bash
cd ~/SistemKasir-Point-of-Sale
bash bin/deploy-web-ubuntu.sh /var/www/mini-pos
sudo systemctl restart apache2
```

Lalu lakukan hard refresh browser dengan `Ctrl + Shift + R`. Deployment diperlukan karena Apache membaca salinan aplikasi dari `/var/www/mini-pos`, bukan otomatis dari folder source di home.

<details>
<summary><strong>File konfigurasi Apache yang penting</strong></summary>

| Lokasi | Fungsi |
|---|---|
| `deploy/apache/mini-pos.conf.example` | Template VirtualHost dari proyek |
| `/etc/apache2/sites-available/mini-pos.conf` | Konfigurasi VirtualHost yang dipasang |
| `/etc/apache2/sites-enabled/` | Daftar situs Apache yang diaktifkan |
| `/var/www/mini-pos/` | Direktori deployment MINI MART |
| `/var/log/apache2/` | Log Apache untuk diagnosis |

</details>

## 🗄️ Konfigurasi database

MINI MART memakai MySQL/MariaDB. Nama database internal yang digunakan adalah `mini_pos`.

### File koneksi

Buat file konfigurasi lokal dari template:

```bash
cp config/database.conf.example config/database.conf
nano config/database.conf
```

Contoh format:

```ini
[client]
host=127.0.0.1
port=3306
user=mini_pos_app
password=PASSWORD_DATABASE_KAMU
database=mini_pos
default-character-set=utf8mb4
```

Sesuaikan host, port, user, dan password dengan instalasi database lokal. Jangan menyalin contoh password ke lingkungan produksi.

Tes koneksi:

```bash
mysql --defaults-extra-file="$PWD/config/database.conf" \
  -e "SELECT DATABASE(), CURRENT_USER();"
```

### Instalasi database baru

> Jalankan bagian ini hanya untuk database baru yang belum berisi data aplikasi.

```bash
mysql -u root -p < database/schema.sql
```

Data contoh bersifat opsional:

```bash
mysql -u root -p mini_pos < database/seed.sql
```

**Untuk database yang sudah digunakan, jangan import ulang `schema.sql` atau `seed.sql`.** Gunakan helper upgrade yang sesuai dengan versi database dan baca panduannya di `docs/`. Sebelum perubahan database, buat backup terlebih dahulu.

### Hak akses database

Akun aplikasi sebaiknya menggunakan hak minimum yang diperlukan, bukan akun `root`. Operasi tertentu memerlukan izin `CREATE TEMPORARY TABLES` selain hak baca/tulis. Detail pemeriksaan dan pemberian izin tersedia di `docs/DATABASE_PRIVILEGES_FIX.md`.

> `config/database.conf` berisi kredensial. File ini tidak boleh diunggah ke GitHub atau dibagikan ke orang lain. Simpan file tersebut di komputer lokal dan pastikan masuk daftar file yang diabaikan Git.

## 📦 Konsep dan aturan bisnis

<details>
<summary><strong>Batch, stok, dan FEFO</strong></summary>

- Setiap penerimaan stok (IN) membentuk batch baru.
- Batch menyimpan jumlah diterima, sisa unit, modal per unit, tanggal penerimaan, kedaluwarsa, dan supplier jika tersedia.
- Penjualan dan pengeluaran stok menggunakan metode **FEFO (First Expired, First Out)**: batch dengan tanggal kedaluwarsa terdekat digunakan lebih dahulu.
- Batch tanpa tanggal kedaluwarsa digunakan setelah batch yang memiliki tanggal kedaluwarsa.
- Stok kedaluwarsa dikeluarkan dari persediaan dan dicatat sebagai pergerakan `EXPIRED`.

</details>

<details>
<summary><strong>HPP dan nilai persediaan</strong></summary>

- **Nilai batch saat diterima** = jumlah diterima × modal per unit.
- **Nilai stok berjalan** = jumlah (sisa unit batch × modal per unit batch).
- **HPP rata-rata tertimbang** = nilai stok berjalan ÷ total sisa unit.
- HPP penjualan diambil dari batch yang benar-benar dialokasikan ke transaksi.
- Perubahan modal penerimaan baru tidak mengubah snapshot biaya transaksi yang sudah selesai.

</details>

<details>
<summary><strong>Harga, promo, PPN, dan pembayaran</strong></summary>

- Harga asli produk tidak ditimpa ketika promo dibuat.
- Harga akhir = harga asli − diskon promo per unit.
- Subtotal = harga akhir × jumlah.
- PPN dihitung berdasarkan subtotal setelah promo dan ditampilkan terpisah dari omzet/laba toko.
- Total pembayaran = subtotal setelah promo + PPN.
- Transaksi menyimpan snapshot harga, promo, PPN, dan biaya batch pada saat checkout.

</details>

<details>
<summary><strong>Laba dan beban persediaan</strong></summary>

- Laba kotor = penjualan bersih setelah promo − HPP unit yang terjual.
- Beban stok non-penjualan mencakup OUT, expired, dan koreksi turun sesuai biaya batch yang tercatat.
- Laba bersih operasional tercatat = laba kotor − beban stok non-penjualan − beban operasional.
- Pembelian stok saat IN menambah nilai persediaan; tidak otomatis menjadi beban laba-rugi pada saat penerimaan.
- Modal unit yang belum terjual tetap menjadi nilai persediaan, bukan HPP penjualan.

</details>

## 🧪 Pengujian

Jalankan dari root proyek:

```bash
bash tests/smoke.sh
```

Pemeriksaan sintaks Bash:

```bash
find bin cli lib cgi-bin tests -type f \
  \( -name '*.sh' -o -name '*.cgi' \) -print0 \
  | xargs -0 -n1 bash -n
```

Pemeriksaan sintaks JavaScript (memerlukan Node.js):

```bash
find web -type f -name '*.js' -print0 \
  | xargs -0 -n1 node --check
```

Smoke test mencakup pengujian otomatis dan mock. Hasilnya bukan pengganti uji integrasi langsung dengan MariaDB dan Apache. Sebelum digunakan untuk operasional sungguhan, uji penerimaan stok, FEFO, expired, adjustment, promo, PPN, checkout, rollback, riwayat, dan laporan pada database pengujian.

## 🛠️ Pemecahan masalah

<details>
<summary><strong>GUI tidak bisa dibuka</strong></summary>

```bash
sudo systemctl status apache2
sudo apachectl configtest
sudo tail -n 50 /var/log/apache2/error.log
```

Pastikan VirtualHost aktif, `mod_cgid` sudah diaktifkan, dan alamat `mini-pos.local` ada di `/etc/hosts`.

</details>

<details>
<summary><strong>Halaman terbuka, tetapi API atau login gagal</strong></summary>

```bash
sudo tail -n 80 /var/log/apache2/mini-pos-error.log
```

Periksa `config/database.conf` di direktori deployment, izin baca untuk Apache, izin folder sesi, dan koneksi MariaDB.

</details>

<details>
<summary><strong>Perubahan GUI belum terlihat</strong></summary>

Pastikan source sudah di-deploy ke `/var/www/mini-pos`, restart Apache bila perlu, lalu tekan `Ctrl + Shift + R` di browser.

</details>

<details>
<summary><strong>Koneksi database ditolak</strong></summary>

```bash
mysql --defaults-extra-file="$PWD/config/database.conf" \
  -e "SELECT DATABASE(), CURRENT_USER(), VERSION();"
```

Periksa host, port, username, password, nama database, dan hak akses akun. Perhatikan bahwa akun `user`@`localhost` berbeda dengan `user`@`127.0.0.1` pada MariaDB/MySQL.

</details>

<details>
<summary><strong>Perintah file Bash menampilkan command not found</strong></summary>

Jalankan program utama dengan `bash bin/pos.sh` atau `./bin/pos.sh` jika executable. File di `lib/modules/` merupakan modul fungsi backend, bukan program mandiri; modul tersebut dimuat oleh bootstrap aplikasi.

</details>

## 📚 Dokumentasi tambahan

- `docs/CODE_FORMATS_V6.md` — format kode otomatis barang, supplier, invoice, dan batch.
- `docs/UBUNTU_UPGRADE_V6.md` — panduan upgrade database terkait format kode v6.
- `docs/FINANCIAL_REPORT_V3_0.md` — konsep dan rumus laporan keuangan.
- `docs/DATABASE_PRIVILEGES_FIX.md` — pemeriksaan hak akses akun database.
- `docs/WINDOWS_GIT_BASH_TESTING.md` — catatan pengujian pada Windows Git Bash.
- `docs/CLI_CHECKOUT_PAYMENT_V6_2.md` — alur pembayaran CLI.
- `docs/CLI_CHECKOUT_QUANTITY_STOCK_V6_4.md` — validasi jumlah terhadap stok pada CLI.

---

<div align="center">

**MINI MART v6.7.1**  
*Point of Sale Administration System*

Dibangun dengan Bash · MySQL/MariaDB · Apache CGI

</div>
