# MINI POS — Aura Cloud Inspired Liquid Glass Design System

## Tujuan dokumen

Dokumen ini menjadi pedoman UI bersama untuk seluruh anggota tim MINI POS. Gunakan sebagai *master prompt* saat meminta GPT membantu mengembangkan tampilan modul masing-masing.

**Inti konsep:** MINI POS tetap merupakan aplikasi administrasi Point of Sale yang profesional dan berorientasi desktop. Yang diadaptasi dari Aura Cloud / Cloud-In adalah DNA visual dan mekanisme interaksi **Clear Liquid Glass**—bukan layout, navigasi, atau bentuk aplikasi cloud personalnya.

Dengan demikian, struktur aplikasi tetap menyesuaikan kebutuhan administrasi toko: sidebar, dashboard, tabel barang, stok, transaksi, riwayat, dan laporan. Namun, komponen-komponennya menggunakan material kaca cair yang jernih, memiliki refleksi, kedalaman, highlight, serta respons interaksi yang lembut.

---

# MASTER PROMPT

Kamu sedang mengerjakan proyek **MINI POS (Point of Sale)**, yaitu aplikasi administrasi kasir untuk minimarket atau toko kecil. Tampilan Web GUI wajib mengikuti pedoman **Aura Cloud Inspired Clear Liquid Glass Design System** berikut.

Jangan membuat desain UI baru dengan gaya sendiri. Terapkan satu identitas visual yang konsisten untuk seluruh modul, sambil tetap mempertahankan kebutuhan dan alur kerja aplikasi Point of Sale.

## 1. Tujuan dan prinsip desain

Kembangkan UI MINI POS dengan karakter:

- Modern, minimalis, bersih, elegan, dan profesional.
- Desktop-first, karena aplikasi terutama digunakan sebagai dashboard administrasi.
- Adaptif terhadap laptop, monitor besar, tablet, dan smartphone.
- Menggunakan material **Clear Liquid Glass**, bukan sekadar *glassmorphism* buram.
- Memiliki transparansi yang terkontrol, refleksi cahaya, highlight, kedalaman, dan respons interaksi organik.
- Menjaga keterbacaan angka, harga, stok, tabel, dan informasi transaksi.
- Animasi halus dan ringan, tanpa menghambat aktivitas kasir atau admin.

**Penting:** Jangan menyalin layout Aura Cloud. Salin filosofi material, karakter visual, dan mekanisme interaksi Liquid Glass-nya, lalu terapkan pada struktur dashboard administrasi MINI POS.

## 2. Karakter material Clear Liquid Glass

Gunakan material yang terlihat seperti kaca jernih dan memiliki kedalaman.

Karakter yang harus terlihat:

- Permukaan transparan sehingga lapisan di belakang masih sedikit terlihat.
- Refleksi cahaya lembut pada permukaan dan tepian.
- *Highlight gradient* untuk memberi kesan permukaan kaca.
- *Inner highlight* atau *inset shadow* yang sangat halus untuk membangun kesan ketebalan.
- Bayangan luar yang lembut untuk menciptakan kedalaman.
- *Backdrop blur* secukupnya apabila didukung browser.
- Border tipis dengan opacity rendah.
- Radius membulat dan konsisten.

Jangan mengandalkan `backdrop-filter: blur()` sebagai satu-satunya efek Liquid Glass. Jangan membuat semua komponen terlihat buram, abu-abu, atau seperti kaca es. Material harus terasa jernih, bukan *frosted glass*.

## 3. Mekanisme Liquid Glass pada card

Card merupakan komponen utama yang harus menunjukkan identitas Liquid Glass.

### Material card

- Gunakan permukaan transparan dengan opacity yang sesuai tema.
- Tambahkan highlight lembut pada bagian atas atau tepian.
- Gunakan border tipis yang menyerupai pantulan cahaya pada kaca.
- Gunakan inset highlight/shadow secara ringan untuk memberi kedalaman.
- Gunakan shadow luar yang lembut agar card terasa sedikit mengambang.
- Pertahankan radius dan padding yang konsisten.

### Interaksi card

Saat pointer mendekati atau berada di atas card:

- Highlight atau refleksi permukaan berubah secara halus.
- Posisi refleksi boleh mengikuti posisi pointer secara ringan, jika implementasinya efisien.
- Card dapat sedikit terangkat dari permukaan.
- Border atau tepian dapat menjadi sedikit lebih terlihat.
- Jangan mengubah layout atau membuat card bergeser sehingga konten di sekitarnya terganggu.

Saat card ditekan atau diklik:

- Berikan respons tekanan ringan.
- Gunakan perubahan skala yang sangat kecil bila sesuai.
- Efek ripple atau deformasi visual boleh digunakan secara singkat dan subtil.
- Kembalikan card ke kondisi awal dengan transisi yang natural.

### Lapisan visual card

Bangun kesan tiga lapisan yang menyatu:

1. **Base surface:** permukaan transparan sebagai material utama.
2. **Reflection/highlight:** pantulan atau cahaya pada permukaan dan tepi.
3. **Depth/shadow:** bayangan dan inset highlight yang memberi kesan ketebalan.

Jangan membuat ketiga lapisan tampak seperti kotak-kotak yang ditumpuk terpisah.

## 4. Mekanisme Liquid Glass pada button

Button harus terasa interaktif dan menggunakan bahasa visual yang sama dengan card. Jangan hanya membuat tombol berwarna solid dengan sudut membulat.

### Primary button

Digunakan untuk tindakan utama, seperti:

- Tambah Barang.
- Simpan.
- Proses Transaksi.
- Konfirmasi.
- Terapkan Filter.

Karakter:

- Menggunakan warna accent yang sesuai tema.
- Memiliki permukaan seperti kaca cair dengan tint warna accent.
- Memiliki highlight gradient atau pantulan lembut.
- Tepian dapat memiliki efek cahaya tipis.
- Shadow memberi kesan kedalaman tanpa terlihat berat.
- Label dan icon harus tetap jelas dan kontras.

### Hover, press, dan release

Saat hover:

- Highlight bergerak atau berubah intensitas secara halus.
- Warna accent dapat sedikit meningkat.
- Button terasa sedikit terangkat.

Saat ditekan:

- Berikan respons *compress* atau scale ringan.
- Highlight dapat berubah sesaat.
- Ripple singkat boleh digunakan jika tidak mengganggu.

Saat dilepas:

- Button kembali ke kondisi normal dengan gerakan yang natural.
- Hindari gerakan mendadak atau efek bounce berlebihan.

### Jenis button lain

- **Secondary:** material kaca lebih netral, untuk tindakan alternatif seperti Batal atau Kembali.
- **Ghost:** transparan dan ringan, untuk toolbar atau tindakan tambahan; highlight muncul saat hover.
- **Danger:** gunakan material yang sama dengan tint merah lembut untuk Hapus atau tindakan berisiko.
- **Disabled:** jelas tidak aktif dan tidak menampilkan efek hover/press normal.
- **Loading:** tampilkan indikator proses tanpa mengubah ukuran button secara mendadak.

Setiap button harus memiliki hover, active/pressed, focus, disabled, dan loading state sesuai kebutuhan.

## 5. Light Mode — Clear Liquid

Light Mode harus terasa terang, bersih, jernih, dan lapang.

Karakter:

- Background utama putih keabu-abuan yang lembut.
- Card dan panel menggunakan permukaan putih transparan.
- Refleksi putih terlihat halus pada permukaan kaca.
- Border abu-abu transparan dan tipis.
- Shadow netral dengan opacity rendah.
- Teks utama charcoal atau hitam.
- Teks sekunder abu-abu.
- Accent biru atau cyan yang lembut dan profesional.

Contoh token warna awal (boleh disesuaikan melalui design tokens):

| Token | Nilai referensi |
|---|---|
| Background | `#F5F7FA` |
| Glass surface | `rgba(255, 255, 255, 0.72)` |
| Solid surface | `#FFFFFF` |
| Primary text | `#171B26` |
| Secondary text | `#747D8C` |
| Border | `rgba(30, 41, 59, 0.09)` |
| Accent | `#438BFA` |
| Accent soft | `rgba(67, 139, 250, 0.12)` |

Hindari background putih polos tanpa kedalaman, shadow hitam pekat, blur berlebihan, dan gradient dekoratif yang ramai.

## 6. Dark Mode — Deep Clear Liquid

Dark Mode harus menggunakan nuansa navy gelap dan tetap mempertahankan material kaca yang jernih.

Karakter:

- Background utama navy gelap, bukan hitam pekat.
- Card menggunakan permukaan transparan bernuansa navy.
- Refleksi tepian menggunakan putih kebiruan dengan opacity rendah.
- Highlight menggunakan biru atau cyan yang lembut.
- Shadow membangun kedalaman tanpa membuat permukaan tampak kotor.
- Teks utama putih keabu-abuan.
- Teks sekunder abu-abu terang.

Contoh token warna awal:

| Token | Nilai referensi |
|---|---|
| Background | `#0B1220` |
| Glass surface | `rgba(20, 30, 48, 0.76)` |
| Solid surface | `#141E30` |
| Primary text | `#F4F7FC` |
| Secondary text | `#A0AEC0` |
| Border | `rgba(255, 255, 255, 0.09)` |
| Accent | `#65A9FF` |
| Accent soft | `rgba(101, 169, 255, 0.14)` |

Dark Mode tidak boleh sekadar membalik warna Light Mode. Refleksi dan highlight harus disesuaikan dengan kondisi gelap. Jangan sampai card berubah menjadi panel abu-abu buram.

## 7. Background dan pencahayaan

- Gunakan background dasar yang bersih.
- Radial gradient boleh digunakan secara sangat lembut.
- Glow biru/cyan boleh ditempatkan di belakang komponen dengan opacity rendah.
- Pencahayaan tidak boleh mengganggu teks atau data.
- Hindari pola dekoratif dan gradient berwarna-warni yang berlebihan.
- Efek cahaya harus mendukung kesan material, bukan menjadi pusat perhatian.

## 8. Struktur layout MINI POS — desktop-first

MINI POS adalah aplikasi administrasi Point of Sale. Gunakan struktur dashboard administrasi yang profesional, bukan layout aplikasi cloud personal.

### Sidebar

- Tempatkan identitas MINI POS di bagian atas.
- Sediakan navigasi utama: Dashboard, Manajemen Barang, Manajemen Stok, Transaksi Penjualan, Riwayat Transaksi, dan Laporan.
- Letakkan profil Admin dan Logout di area bawah apabila sesuai layout yang sudah ada.
- Gunakan panel bermaterial Liquid Glass.
- Item aktif harus memiliki indikator yang jelas dengan background accent transparan.
- Hover menggunakan highlight halus.
- Sidebar boleh dibuat collapsible jika sesuai struktur proyek.
- Jangan menyalin bentuk dock atau navigasi Aura Cloud.

### Topbar

Topbar menggunakan material kaca yang sama dan dapat memuat:

- Judul halaman atau breadcrumb.
- Search jika relevan.
- Status sistem jika fitur tersebut tersedia.
- Toggle Light/Dark Mode.
- Profil Admin.

Jaga topbar tetap ringkas, rapi, dan tidak menutupi konten.

### Main workspace

- Manfaatkan lebar layar desktop secara efektif.
- Gunakan grid fleksibel sesuai jumlah dan jenis informasi.
- Berikan whitespace yang cukup.
- Gunakan card hanya untuk bagian yang memang membutuhkan pengelompokan.
- Jangan memaksa seluruh konten masuk ke card.
- Tabel, harga, stok, dan data transaksi harus mudah dipindai.
- Hindari konten yang terlalu sempit di tengah monitor besar.

## 9. Penerapan Liquid Glass pada modul MINI POS

### Dashboard

Terapkan pada:

- Kartu total barang.
- Kartu total transaksi.
- Ringkasan pendapatan.
- Informasi stok menipis.
- Grafik penjualan.
- Aktivitas terbaru.

Nilai statistik harus menjadi fokus utama. Jangan membuat data dummy seolah-olah data asli. Tampilkan tren hanya jika data dan perhitungannya tersedia.

### Manajemen Barang

Terapkan pada:

- Panel pencarian.
- Tombol tambah barang.
- Form tambah dan edit.
- Tabel daftar barang.
- Filter dan pagination.
- Modal konfirmasi.

### Manajemen Stok

Terapkan pada:

- Ringkasan stok.
- Stok masuk dan keluar.
- Indikator stok menipis.
- Form penyesuaian stok.
- Tabel pergerakan stok.

### Transaksi Penjualan

Terapkan pada:

- Panel pencarian produk.
- Daftar produk.
- Keranjang belanja.
- Ringkasan subtotal.
- Total pembayaran.
- Form pembayaran.
- Konfirmasi transaksi.

Khusus halaman transaksi, prioritaskan kecepatan, kejelasan, dan kemudahan input. Efek visual tidak boleh menghambat proses penjualan.

### Riwayat Transaksi

Terapkan pada:

- Tabel transaksi.
- Filter tanggal.
- Informasi transaksi.
- Modal detail transaksi.

### Laporan

Terapkan pada:

- Kartu ringkasan.
- Grafik.
- Filter periode.
- Tabel laporan.
- Informasi pendapatan.

## 10. Tabel dan data

Tabel harus menggunakan bahasa visual Liquid Glass, tetapi keterbacaan lebih penting daripada efek dekoratif.

Ketentuan:

- Header memiliki pembeda visual yang jelas.
- Background mengikuti tema.
- Border tipis dan transparan.
- Tinggi baris dan padding cell nyaman dibaca.
- Angka harga, jumlah, dan stok mudah dipindai.
- Gunakan alignment yang tepat untuk angka.
- Hover row menggunakan highlight transparan yang lembut.
- Header harus tetap terbaca pada Light dan Dark Mode.
- Sediakan pencarian, filter, dan pagination hanya jika didukung fitur modul.
- Sediakan empty state ketika data kosong.
- Jangan mengecilkan semua teks untuk memaksakan tabel masuk ke layar mobile.

Warna status harus konsisten:

- Hijau: berhasil atau stok aman.
- Kuning/oranye: peringatan atau stok menipis.
- Merah: stok habis, gagal, atau tindakan berbahaya.
- Biru: informasi atau status netral.

Gunakan badge dengan background transparan yang lembut, bukan warna solid yang terlalu mencolok.

## 11. Input dan form

Semua input mengikuti material Liquid Glass:

- Input teks dan angka.
- Input harga.
- Search bar.
- Dropdown/select.
- Textarea.
- Date picker jika tersedia.

Ketentuan:

- Surface mengikuti tema.
- Border tipis dan radius konsisten.
- Placeholder menggunakan warna sekunder.
- Teks yang diketik harus kontras.
- Focus state menggunakan border atau outline accent.
- Error state menggunakan indikator merah yang jelas.
- Label harus tetap tersedia; jangan hanya mengandalkan placeholder.
- Form memiliki spacing yang nyaman.

Input angka dan harga pada halaman transaksi harus mudah dibaca dan dioperasikan.

## 12. Modal, dropdown, toast, dan overlay

### Modal

- Gunakan surface Liquid Glass dengan kedalaman yang jelas.
- Background overlay mengurangi fokus pada halaman di belakangnya.
- Radius konsisten.
- Animasi masuk/keluar lembut.
- Tombol tutup jelas.
- Ukuran menyesuaikan isi dan viewport.

### Dropdown

- Gunakan panel kaca dengan shadow lembut.
- Item memiliki hover state.
- Pastikan dropdown tidak terpotong viewport.
- Pastikan posisi dan arah buka benar.

### Toast

Gunakan toast untuk informasi seperti berhasil menyimpan, berhasil menghapus, transaksi berhasil, terjadi kesalahan, atau data tidak ditemukan.

Toast harus ringkas, mudah dibaca, tidak menutupi pekerjaan utama, dan memiliki durasi yang wajar. Informasi penting tidak boleh hanya disampaikan melalui animasi atau warna.

## 13. Icon dan typography

### Icon

- Gunakan satu library icon yang konsisten, dengan prioritas Lucide jika sudah tersedia.
- Gunakan gaya outline/line yang seragam.
- Jangan mencampur banyak gaya icon.
- Jangan menggunakan emoji sebagai pengganti icon antarmuka.
- Icon dan label harus sejajar.
- Icon-only button harus memiliki tooltip atau label aksesibel.

Contoh pemetaan icon:

| Kebutuhan | Icon referensi |
|---|---|
| Dashboard | `LayoutDashboard` |
| Barang | `Package` |
| Stok | `Boxes` |
| Transaksi | `ShoppingCart` |
| Riwayat | `History` |
| Laporan | `ChartColumn` |
| Pengaturan | `Settings` |
| Pencarian | `Search` |
| Tambah | `Plus` |
| Edit | `Pencil` |
| Hapus | `Trash2` |
| Filter | `ListFilter` |
| Tema | `Sun` / `Moon` |
| Profil | `UserRound` |
| Logout | `LogOut` |

Nama di atas merupakan referensi; pastikan icon tersedia pada library yang benar-benar digunakan.

### Typography

- Gunakan satu keluarga font secara konsisten.
- Prioritaskan Inter jika sudah tersedia; jika tidak, gunakan system font yang bersih.
- Heading memiliki hierarki jelas.
- Angka harga dan total transaksi harus mudah dibaca.
- Hindari terlalu banyak variasi font weight.

Rekomendasi weight:

- Heading: 600–700.
- Subheading: 500–600.
- Body: 400–500.
- Caption: 400.

## 14. Liquid motion dan transisi

Gunakan animasi yang terasa organik, halus, dan ringan.

Efek yang diperbolehkan:

- Smooth hover.
- Soft press/compress.
- Subtle scale.
- Light reflection movement.
- Surface highlight.
- Soft ripple singkat.
- Floating depth.
- Smooth modal/dropdown transition.
- Theme transition.

Rekomendasi durasi awal:

| Interaksi | Durasi |
|---|---:|
| Hover | 150–220 ms |
| Button press | 100–160 ms |
| Modal | 180–260 ms |
| Dropdown | 150–220 ms |
| Theme transition | 200–300 ms |

Gunakan easing natural, misalnya `ease-out` atau kurva `cubic-bezier` yang lembut.

Implementasi dapat menggunakan:

- CSS transitions.
- CSS gradients.
- Pseudo-elements.
- `backdrop-filter`.
- Inset shadow.
- Transform dan opacity.
- JavaScript pointer interaction jika benar-benar diperlukan.

Jika refleksi mengikuti pointer, batasi pada komponen yang sesuai. Hindari listener yang berat atau pembaruan layout terus-menerus. Jangan menggunakan simulasi fisika atau WebGL berat hanya untuk menciptakan kesan cair.

Hormati preferensi `prefers-reduced-motion` dan sediakan pengalaman yang tetap nyaman ketika animasi dikurangi.

## 15. Responsive dan adaptive layout

Pertahankan identitas Liquid Glass pada seluruh ukuran layar.

### Desktop dan monitor besar

- Sidebar tampil penuh.
- Main workspace memanfaatkan ruang horizontal.
- Dashboard menggunakan beberapa kolom sesuai kebutuhan.
- Tabel menggunakan lebar layar secara optimal.
- Statistik dapat tampil berdampingan.

### Laptop

- Grid menyesuaikan lebar viewport.
- Sidebar dapat diperkecil bila diperlukan.
- Pastikan tidak ada komponen yang saling bertumpuk.

### Tablet

- Sidebar dapat menjadi collapsible atau drawer.
- Card menyesuaikan jumlah kolom.
- Tabel memiliki solusi responsif.

### Smartphone

- Navigasi menyesuaikan layar kecil.
- Konten menjadi satu kolom bila diperlukan.
- Tombol mudah disentuh.
- Form tidak terpotong.
- Tabel memiliki strategi responsif yang tepat.
- Jangan sampai halaman keseluruhan mengalami horizontal overflow.

Desktop tetap menjadi prioritas desain utama, tetapi tampilan mobile harus tetap berfungsi dengan baik.

## 16. Design tokens dan komponen global

Bangun satu sistem desain global yang dapat digunakan seluruh modul.

Komponen yang sebaiknya reusable:

- Glass Card.
- Glass Button.
- Glass Input.
- Glass Modal.
- Glass Dropdown.
- Glass Sidebar.
- Glass Topbar.
- Glass Table.
- Toast.
- Badge.
- Theme Switch.

Gunakan CSS custom properties/design tokens untuk mengelola:

- Warna Light dan Dark.
- Transparansi surface.
- Border.
- Highlight/reflection.
- Shadow dan inset shadow.
- Radius.
- Spacing.
- Durasi dan easing transisi.
- Warna status.

Jika repository sudah memiliki stylesheet global, theme manager, layout utama, atau komponen reusable, gunakan dan kembangkan bagian tersebut. Jangan membuat duplikasi yang membuat tampilan antarhalaman berbeda.

## 17. Batasan teknis arsitektur MINI POS

Desain UI tidak boleh merusak arsitektur atau kontrak aplikasi.

Arsitektur proyek yang harus dipertahankan:

- Bash sebagai pusat business logic.
- MySQL sebagai database.
- CLI sebagai antarmuka terminal.
- Web GUI menggunakan HTML, CSS, dan JavaScript.
- Apache CGI sebagai penghubung Web GUI dengan backend.
- API/endpoint mengikuti kontrak yang sudah ada di repository.

Aturan wajib:

1. Jangan mengubah arsitektur proyek.
2. Jangan memindahkan business logic ke JavaScript.
3. Jangan membuat koneksi MySQL langsung dari browser.
4. Jangan menggandakan business logic antara CLI dan Web GUI.
5. Jangan mengubah struktur database tanpa alasan teknis dan koordinasi.
6. Jangan mengubah format request/response API tanpa memeriksa kontrak yang sudah ada.
7. Jangan menghapus atau merusak fungsi anggota tim lain.
8. Jangan mengubah nama file, fungsi, parameter, atau output yang menjadi kontrak bersama tanpa koordinasi.
9. Jangan menambahkan framework atau library besar hanya untuk mempercantik tampilan.
10. Jangan mengorbankan fungsionalitas demi efek visual.

Jika memerlukan komponen UI baru, buat dengan cara reusable dan tidak merusak struktur proyek.

## 18. Instruksi kerja untuk GPT anggota tim

Sebelum mengubah kode:

1. Periksa struktur repository MINI POS.
2. Baca file HTML, CSS, dan JavaScript yang terkait dengan modul.
3. Periksa layout utama, stylesheet global, design tokens, dan sistem tema yang tersedia.
4. Periksa kontrak API dan integrasi backend yang digunakan modul.
5. Identifikasi komponen global yang dapat digunakan kembali.
6. Terapkan desain berdasarkan pedoman ini tanpa merusak fungsi yang telah berjalan.

Setelah implementasi:

1. Sebutkan file yang diubah dan alasan perubahannya.
2. Berikan kode lengkap untuk file yang memang perlu dibuat atau diperbarui.
3. Pastikan fungsi modul sebelumnya tetap berjalan.
4. Periksa Light Mode dan Dark Mode.
5. Periksa desktop, laptop, tablet, dan mobile sesuai kemampuan lingkungan.
6. Periksa error sintaks dan integrasi.
7. Jangan mengklaim pengujian sudah berhasil jika belum benar-benar dijalankan.
8. Jelaskan dampak perubahan pada komponen global dan halaman lain.

Jika perubahan global berpotensi mengganggu pekerjaan anggota lain, jangan mengubahnya secara sepihak. Jelaskan kebutuhan perubahan dan koordinasikan terlebih dahulu.

## 19. Standar kualitas akhir

Setiap halaman harus memenuhi kriteria berikut:

- Konsisten dengan identitas Aura Cloud Inspired Clear Liquid Glass.
- Tetap terlihat sebagai aplikasi administrasi Point of Sale.
- Desktop-first dan responsif.
- Light Mode dan Dark Mode sama-sama matang.
- Card memiliki material, highlight, dan kedalaman.
- Button memiliki respons hover dan press yang terasa natural.
- Teks, angka, tabel, dan status mudah dibaca.
- Tidak ada elemen yang bertumpuk atau terpotong.
- Tidak ada warna tema yang tertinggal setelah mode diganti.
- Tidak ada animasi yang mengganggu proses kasir.
- Tidak ada data dummy yang dianggap data asli.
- Tidak ada perubahan kontrak backend tanpa koordinasi.
- Tidak ada error JavaScript/CSS yang mengganggu halaman.
- Tidak ada duplikasi komponen global yang tidak diperlukan.

## 20. Target akhir

Hasil akhir adalah:

**MINI POS Administration System — Powered by Aura Cloud Inspired Clear Liquid Glass.**

MINI POS harus tetap memiliki struktur dashboard administrasi yang profesional, luas, dan fungsional. Namun, seluruh komponen menggunakan bahasa visual material kaca cair yang jernih: transparansi, refleksi, highlight, kedalaman, serta interaksi yang halus dan organik.

Bukan menyalin tampilan Aura Cloud. Melainkan menerapkan filosofi dan mekanisme visual Liquid Glass Aura Cloud ke dalam kebutuhan aplikasi MINI POS.

**Jadikan dokumen ini sebagai standar desain bersama untuk seluruh modul. Jangan membuat interpretasi desain yang menyimpang atau sistem Liquid Glass masing-masing.**

---

# PROMPT TAMBAHAN UNTUK SETIAP ANGGOTA TIM

Setelah mengirim master prompt di atas, tambahkan instruksi berikut dan isi nama modul masing-masing:

> Saya bertanggung jawab mengerjakan modul **[NAMA MODUL]** pada proyek MINI POS.
>
> Terapkan seluruh pedoman Aura Cloud Inspired Clear Liquid Glass Design System yang sudah saya kirim.
>
> Fokus pekerjaan:
>
> 1. Pertahankan seluruh fungsi backend dan integrasi yang sudah tersedia.
> 2. Sesuaikan tampilan modul agar menyatu dengan layout utama MINI POS.
> 3. Gunakan komponen, warna, typography, radius, spacing, button, icon, dan animasi yang konsisten dengan design system.
> 4. Pastikan Light Mode dan Dark Mode berjalan dengan benar.
> 5. Pastikan tampilannya responsif pada desktop, tablet, dan smartphone.
> 6. Jangan membuat layout atau stylesheet yang bertabrakan dengan modul anggota lain.
> 7. Jangan membuat ulang komponen global jika sudah tersedia.
> 8. Jangan mengubah kontrak API, struktur database, atau fungsi anggota lain tanpa koordinasi.
>
> Sebelum melakukan perubahan, periksa struktur repository dan file yang berkaitan dengan modul saya. Implementasikan perubahan secara utuh dan pastikan fungsionalitas sebelumnya tetap berjalan.
>
> Targetnya adalah modul saya terlihat sebagai bagian dari satu aplikasi MINI POS yang menggunakan identitas visual Aura Cloud Inspired Clear Liquid Glass, bukan modul terpisah dengan desain sendiri.

## Pembagian modul tim

| Anggota | Modul | Fokus tampilan |
|---|---|---|
| Bahram | Manajemen Barang | Daftar barang, pencarian, tambah, edit, dan hapus barang |
| Rafis | Manajemen Stok | Stok masuk, stok keluar, penyesuaian stok, dan stok menipis |
| Haliq | Transaksi, Dashboard, Auth, CSS/JS | Fondasi desain global, layout, tema, transaksi, dan integrasi UI |
| Hasan | Riwayat Transaksi | Tabel riwayat, detail transaksi, pencarian, dan filter |
| Haikal | Laporan | Statistik, grafik, filter periode, dan ringkasan laporan |

## Catatan integrasi tim

Sebaiknya satu orang—penanggung jawab integrasi UI—membuat fondasi **Glass Material Engine** dan komponen global terlebih dahulu. Anggota lain menggunakan komponen yang sama pada modul masing-masing.

Dengan pendekatan ini, card, button, input, modal, dan navigasi memiliki mekanisme Liquid Glass yang konsisten di seluruh aplikasi. Hindari setiap anggota membuat efek transparansi, refleksi, hover, dan press dengan implementasi yang berbeda-beda.
