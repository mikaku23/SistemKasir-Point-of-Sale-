/* MINI MART v4.4 — one shared shell, system health status, and help center. */
(() => {
  'use strict';

  const root = document.documentElement;
  const body = document.body;
  const page = body?.dataset.page || '';
  const isLoginPage = page === 'login';
  const savedTheme = (() => {
    try { return localStorage.getItem('mini-pos-theme'); } catch { return null; }
  })();
  const preferredTheme = window.matchMedia?.('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';

  const setTheme = theme => {
    const next = theme === 'dark' ? 'dark' : 'light';
    root.dataset.theme = next;
    document.querySelectorAll('[data-theme-icon]').forEach(node => {
      node.textContent = next === 'dark' ? '☾' : '☼';
    });
    document.querySelectorAll('[data-theme-toggle]').forEach(node => {
      const label = next === 'dark' ? 'Aktifkan tema terang' : 'Aktifkan tema gelap';
      node.setAttribute('aria-label', label);
      node.setAttribute('title', label);
    });
    try { localStorage.setItem('mini-pos-theme', next); } catch { /* Keep current in-memory theme. */ }
  };

  setTheme(savedTheme || preferredTheme);

  const bindThemeButton = button => {
    if (!button || button.dataset.themeBound === '1') return;
    button.dataset.themeBound = '1';
    button.addEventListener('click', () => setTheme(root.dataset.theme === 'dark' ? 'light' : 'dark'));
  };

  const ensureUtilityActions = () => {
    const actions = document.querySelector('.topbar-actions, .login-utility-actions');
    if (!actions) return null;

    let themeButton = actions.querySelector('[data-theme-toggle]');
    if (!themeButton) {
      themeButton = document.createElement('button');
      themeButton.type = 'button';
      themeButton.className = 'theme-toggle';
      themeButton.dataset.themeToggle = '';
      themeButton.innerHTML = '<span data-theme-icon aria-hidden="true">☼</span>';
      actions.prepend(themeButton);
    }
    bindThemeButton(themeButton);

    let helpButton = actions.querySelector('[data-help-open]');
    if (!helpButton) {
      helpButton = document.createElement('button');
      helpButton.type = 'button';
      helpButton.className = 'icon-button help-trigger';
      helpButton.dataset.helpOpen = '';
      helpButton.textContent = '?';
      helpButton.setAttribute('aria-label', 'Buka petunjuk MINI MART');
      helpButton.title = 'Petunjuk penggunaan';
      themeButton.insertAdjacentElement('afterend', helpButton);
    }
    return { actions, helpButton };
  };

  const setupHelpCenter = () => {
    const utility = ensureUtilityActions();
    if (!utility) return;
    let dialog = document.getElementById('mini-pos-help-dialog');
    if (!dialog) {
      dialog = document.createElement('dialog');
      dialog.id = 'mini-pos-help-dialog';
      dialog.className = 'glass-dialog help-dialog';
      dialog.setAttribute('aria-labelledby', 'mini-pos-help-title');
      dialog.innerHTML = `
        <div class="dialog-heading help-dialog-heading">
          <div><p class="eyebrow">PUSAT BANTUAN / MINI MART 6.7</p><h2 id="mini-pos-help-title">Petunjuk Penggunaan</h2><p class="help-intro">Panduan operasional untuk memahami menu, persediaan, transaksi, pembayaran, dan laporan MINI MART.</p></div>
          <button class="icon-button" type="button" data-help-close aria-label="Tutup petunjuk">×</button>
        </div>
        <section class="help-section help-formula">
          <div class="help-section-title"><div><p class="eyebrow">RUMUS INTI</p><h3>Bagaimana keuntungan dihitung?</h3></div><span class="soft-badge">HPP berbasis batch FEFO</span></div>
          <div class="help-equation">
            <article><span class="help-step">1</span><div><strong>Hasil penjualan bersih</strong><p>Harga akhir setelah promo × jumlah terjual.</p></div></article>
            <b aria-hidden="true">−</b>
            <article><span class="help-step">2</span><div><strong>Modal barang terjual (HPP)</strong><p>Modal per unit batch × jumlah dari batch yang terjual.</p></div></article>
            <b aria-hidden="true">=</b>
            <article class="help-equation-result"><span class="help-step">3</span><div><strong>Laba kotor</strong><p>Keuntungan dari kegiatan penjualan.</p></div></article>
          </div>
          <p class="help-note">Modal seluruh batch ditampilkan sebagai informasi investasi/pembelian stok, tetapi tidak dikurangi sekaligus dari penjualan periode ini. Unit yang belum terjual masih menjadi persediaan. PPN dibayar pembeli dan ditampilkan terpisah dari pendapatan toko.</p>
        </section>
        <div class="help-guide-grid">
          <article class="help-section"><h3>Dashboard</h3><p>Gunakan dashboard untuk melihat ringkasan aktivitas penjualan, stok menipis, HPP, dan hasil operasional hari ini. Angka mengikuti data yang tersimpan di database.</p></article>
          <article class="help-section"><h3>Manajemen Barang</h3><p>Kelola kode, nama, harga jual, batas stok minimum, dan status produk. Perubahan data barang tidak menghapus riwayat transaksi yang sudah tercatat.</p></article>
          <article class="help-section"><h3>Makna kode barang — BRG-YY-NNN</h3><p><strong>BRG</strong> berarti Barang. <strong>YY</strong> adalah dua digit tahun saat data barang dibuat. <strong>NNN</strong> adalah ID barang dari database, minimal tiga digit dan ditambahkan nol di depan bila perlu. Contoh ID 3 pada 2026 menjadi <strong>BRG-26-003</strong>; ID 1003 tetap <strong>BRG-26-1003</strong> (tidak dipotong).</p></article>
          <article class="help-section"><h3>Makna kode supplier — SUP-YY-NNN</h3><p><strong>SUP</strong> berarti Supplier. <strong>YY</strong> adalah dua digit tahun pembuatan data supplier. <strong>NNN</strong> adalah ID supplier minimal tiga digit. Contoh supplier ID 5 pada 2026 menjadi <strong>SUP-26-005</strong>.</p></article>
          <article class="help-section"><h3>Makna nomor transaksi — INV-YYMMDD-NNNN-RRR</h3><p><strong>INV</strong> berarti Invoice/transaksi. <strong>YYMMDD</strong> adalah tanggal transaksi: tahun, bulan, dan hari. <strong>NNNN</strong> adalah ID transaksi database minimal empat digit (misalnya ID 1 menjadi 0001). <strong>RRR</strong> adalah angka acak tiga digit sebagai pembeda kode tampilan. Contoh: <strong>INV-260408-0001-092</strong>. ID transaksi tetap menjadi identitas internal utama.</p></article>
          <article class="help-section"><h3>Makna kode batch — BATCH-NNNN-PPP-SSS-YYMMDD</h3><p><strong>BATCH</strong> menandai satu kelompok penerimaan stok. <strong>NNNN</strong> adalah ID batch minimal empat digit. <strong>PPP</strong> adalah tiga digit terakhir ID barang. <strong>SSS</strong> adalah tiga digit terakhir ID supplier. <strong>YYMMDD</strong> adalah tanggal penerimaan batch. Contoh <strong>BATCH-0009-003-005-260112</strong>: batch ID 9, barang ID berakhiran 003, supplier ID berakhiran 005, diterima 12 Januari 2026.</p></article>
          <article class="help-section"><h3>Arti angka 0 dan 000 jika data tidak tersedia</h3><p><strong>0</strong> adalah penanda bahwa nilai kode/ID atau bagian teks yang dipasangkan dengan kode tidak tersedia; contoh tampilan <strong>BRG-26-003 — 0</strong> berarti nama/deskripsi barang tidak tersedia. Sistem tidak menampilkan tanda pisah kosong setelah kode. Khusus segmen supplier pada kode batch, <strong>SSS = 000</strong> berarti batch tidak terhubung ke supplier, misalnya batch hasil valuasi saldo stok lama atau batch historis tanpa data supplier. Angka 0 bukan ID database yang valid dan bukan kode supplier sungguhan.</p></article>
          <article class="help-section"><h3>Angka ID, status, dan jumlah</h3><p><strong>ID</strong> adalah nomor unik internal dari database dan tidak sama dengan kode tampilan. ID 0 pada tampilan hanya penanda data ID tidak tersedia. Status <strong>1</strong> berarti aktif dan <strong>0</strong> berarti nonaktif pada field status yang menggunakan aturan tersebut. Jumlah stok 0 berarti tidak ada unit tersedia; persentase 0% berarti tidak ada diskon/PPN aktif sesuai konteksnya. Untuk harga atau HPP yang belum diketahui, aplikasi tetap menandainya sebagai belum lengkap—tidak menganggap biaya yang belum tercatat sebagai biaya sungguhan Rp0.</p></article>
          <article class="help-section"><h3>Kode pergerakan stok</h3><p><strong>IN</strong> berarti barang masuk dari supplier dan membentuk batch baru. <strong>OUT</strong> berarti barang keluar manual, bukan penjualan pelanggan. <strong>SALE</strong> berarti stok keluar karena checkout berhasil dan dialokasikan ke batch menggunakan FEFO. <strong>ADJUSTMENT</strong> berarti koreksi hasil hitung fisik; koreksi naik memerlukan dasar modal, sedangkan koreksi turun dicatat sebagai pengurangan stok. <strong>EXPIRED</strong> berarti stok dikeluarkan karena kedaluwarsa. Kode-kode ini adalah jenis pergerakan, bukan nomor ID.</p></article>
          <article class="help-section"><h3>Pengelolaan Stok</h3><p>Stok masuk (IN) membentuk batch dan membutuhkan jumlah serta modal pembelian. Stok keluar (OUT) dan penyesuaian wajib memiliki alasan agar riwayat persediaan dapat ditelusuri.</p></article>
          <article class="help-section"><h3>Batch dan FEFO</h3><p>Setiap penerimaan stok membentuk batch. Saat penjualan, sistem mengutamakan batch dengan tanggal kedaluwarsa terdekat (FEFO). Masukkan tanggal kedaluwarsa berdasarkan label atau bukti barang.</p></article>
          <article class="help-section"><h3>Valuasi stok lama</h3><p>Stok sebelum fitur batch harus direkonsiliasi melalui Valuasi saldo stok lama. Masukkan modal dan tanggal berdasarkan bukti yang dapat dipertanggungjawabkan; jangan menebak.</p></article>
          <article class="help-section"><h3>Transaksi, promo, dan PPN</h3><p>Pilih barang dan jumlah, periksa ringkasan pembayaran, lalu masukkan uang yang diterima. Server menghitung ulang promo, stok, HPP, dan PPN saat checkout. Pengaturan baru berlaku untuk transaksi berikutnya.</p></article>
          <article class="help-section"><h3>Struk pembayaran</h3><p>Setelah transaksi berhasil, pilih Unduh PDF untuk menyimpan bukti pembayaran atau Cetak Struk untuk mencetaknya. Struk pelanggan tidak menampilkan HPP, modal batch, atau data internal lainnya.</p></article>
          <article class="help-section"><h3>Laporan keuangan</h3><p>Pilih rentang tanggal untuk melihat kesimpulan periode. Gunakan Lihat Detail Laporan untuk menelusuri batch, HPP, diskon, PPN, biaya operasional, stok keluar, dan rekonsiliasi.</p></article>
          <article class="help-section"><h3>Status sistem</h3><p>Indikator di bagian bawah sidebar memeriksa koneksi backend Bash/CGI dan MariaDB. Hijau berarti terhubung, kuning berarti sedang memeriksa, dan merah berarti koneksi gagal.</p></article>
          <article class="help-section"><h3>Mode terang dan gelap</h3><p>Gunakan tombol tema di kanan atas. Pilihan tema disimpan di browser dan dipakai kembali saat membuka menu lain.</p></article>
        </div>
        <div class="help-dialog-footer"><span>MINI MART · Minimarket Administration System</span><button class="button button-primary" type="button" data-help-close>Selesai</button></div>`;
      document.body.append(dialog);
      dialog.querySelectorAll('[data-help-close]').forEach(button => button.addEventListener('click', () => dialog.close()));
      dialog.addEventListener('click', event => { if (event.target === dialog) dialog.close(); });
    }
    if (utility.helpButton.dataset.helpBound !== '1') {
      utility.helpButton.dataset.helpBound = '1';
      utility.helpButton.addEventListener('click', () => {
        if (typeof dialog.showModal === 'function') dialog.showModal();
        else dialog.setAttribute('open', '');
      });
    }
  };

  const NAV_ITEMS = [
    ['dashboard', '/dashboard.html', '◫', 'Dashboard'],
    ['products', '/pages/products.html', '▦', 'Manajemen Barang'],
    ['suppliers', '/pages/suppliers.html', '♧', 'Supplier'],
    ['inventory', '/pages/inventory.html', '▤', 'Pengelolaan Stok'],
    ['transactions', '/pages/transactions.html', '＋', 'Transaksi Penjualan'],
    ['history', '/pages/history.html', '◷', 'Riwayat Transaksi'],
    ['reports', '/pages/reports.html', '▥', 'Laporan Keuangan'],
  ];

  const makeSystemStatus = () => {
    const status = document.createElement('div');
    status.className = 'system-indicator';
    status.dataset.systemStatus = '';
    status.dataset.state = 'checking';
    status.setAttribute('role', 'status');
    status.innerHTML = '<i class="status-dot" aria-hidden="true"></i><span class="system-status-copy"><span data-system-label>Memeriksa koneksi...</span><small>Backend Bash + MariaDB</small></span>';
    return status;
  };

  // Rebuild the navigation/footer from one canonical definition. This prevents
  // small markup differences between individual pages from accumulating.
  const setupSidebar = () => {
    document.querySelectorAll('.sidebar').forEach(sidebar => {
      let brand = sidebar.querySelector('.brand');
      if (!brand) {
        brand = document.createElement('a');
        brand.className = 'brand';
        brand.href = '/dashboard.html';
        brand.innerHTML = '<span class="brand-mark">MM</span><span>MINI MART<small>Minimarket Management System</small></span>';
      }

      const caption = document.createElement('p');
      caption.className = 'nav-caption';
      caption.textContent = 'WORKSPACE';

      const nav = document.createElement('nav');
      nav.setAttribute('aria-label', 'Navigasi utama');
      NAV_ITEMS.forEach(([key, href, symbol, label]) => {
        const link = document.createElement('a');
        link.href = href;
        link.dataset.navPage = key;
        if (page === key) {
          link.className = 'active';
          link.setAttribute('aria-current', 'page');
        }
        const icon = document.createElement('span');
        icon.className = 'nav-symbol';
        icon.setAttribute('aria-hidden', 'true');
        icon.textContent = symbol;
        link.append(icon, document.createTextNode(label));
        nav.append(link);
      });

      const bottom = document.createElement('div');
      bottom.className = 'sidebar-bottom';
      bottom.append(makeSystemStatus());
      const logout = document.createElement('button');
      logout.type = 'button';
      logout.className = 'button button-quiet sidebar-logout';
      logout.dataset.logout = '';
      logout.textContent = 'Keluar';
      bottom.append(logout);

      sidebar.replaceChildren(brand, caption, nav, bottom);
    });
  };

  const setupLoginStatus = () => {
    const card = document.querySelector('.login-card');
    if (!card) return;
    let status = card.querySelector('[data-system-status]');
    if (!status) {
      status = makeSystemStatus();
      status.classList.add('login-system-status');
      card.append(status);
    }
  };

  const setConnectionStatus = (state, message) => {
    document.querySelectorAll('[data-system-status]').forEach(status => {
      status.dataset.state = state;
      const label = status.querySelector('[data-system-label]');
      if (label) label.textContent = message;
      status.setAttribute('aria-label', `Status sistem: ${message}`);
      status.title = `Backend Bash + MariaDB: ${message}`;
    });
  };

  const normalizeAdminChip = username => {
    if (isLoginPage) return;
    document.querySelectorAll('.topbar-actions').forEach(actions => {
      let chip = actions.querySelector('.admin-chip');
      if (!chip) {
        chip = document.createElement('div');
        chip.className = 'admin-chip';
        actions.append(chip);
      }
      const existing = chip.querySelector('[data-admin-name]')?.textContent?.trim();
      const current = username || (existing && existing !== '...' ? existing : 'Admin');
      const initial = current.charAt(0).toLocaleUpperCase('id-ID') || 'A';
      chip.replaceChildren();
      const avatar = document.createElement('span');
      avatar.className = 'admin-avatar';
      avatar.textContent = initial;
      avatar.setAttribute('aria-hidden', 'true');
      const label = document.createElement('span');
      label.className = 'admin-label';
      label.append(document.createTextNode('Admin'));
      const name = document.createElement('strong');
      name.dataset.adminName = '';
      name.textContent = current;
      label.append(name);
      chip.append(avatar, label);
      chip.setAttribute('aria-label', `Login sebagai Admin ${current}`);
    });
  };

  const checkSystemHealth = async () => {
    try {
      await window.MINIPOS_API.apiRequest('system.health', { csrf: false });
      setConnectionStatus('connected', 'Sistem terhubung');
      return true;
    } catch {
      setConnectionStatus('offline', 'Tidak terhubung');
      return false;
    }
  };

  setupHelpCenter();
  if (isLoginPage) {
    setupLoginStatus();
    window.MINIPOS_AUTH_READY = Promise.resolve(null);
    void checkSystemHealth();
    window.setInterval(() => { if (!document.hidden) void checkSystemHealth(); }, 30000);
    return;
  }

  setupSidebar();
  normalizeAdminChip('');

  document.querySelectorAll('[data-logout]').forEach(logout => {
    if (logout.dataset.bound === '1') return;
    logout.dataset.bound = '1';
    logout.addEventListener('click', async () => {
      logout.disabled = true;
      try { await window.MINIPOS_API.apiRequest('auth.logout', { method: 'POST', body: {} }); }
      catch (error) { console.error('Logout request failed:', error); }
      finally { window.location.href = '/login.html'; }
    });
  });

  window.MINIPOS_AUTH_READY = (async () => {
    if (!await checkSystemHealth()) return null;
    try {
      const result = await window.MINIPOS_API.apiRequest('auth.me', { csrf: false });
      normalizeAdminChip(result.data.username || 'Admin');
      return result.data;
    } catch (error) {
      setConnectionStatus('offline', 'Sesi tidak tersedia');
      return null;
    }
  })();

  window.setInterval(() => {
    if (!document.hidden) void checkSystemHealth();
  }, 30000);
})();
