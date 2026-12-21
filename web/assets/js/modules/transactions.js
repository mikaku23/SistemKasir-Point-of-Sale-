/* MINI MART cashier, PPN and promotions UI. All calculations remain in Bash/MySQL. */
(() => {
  'use strict';
  document.addEventListener('DOMContentLoaded', async () => {
    if (document.body.dataset.page !== 'transactions') return;

    const $ = selector => document.querySelector(selector);
    const api = window.MINIPOS_API;
    const form = $('#transaction-form');
    const list = $('#transaction-items');
    const paidInput = $('#transaction-paid');
    const totalOutput = $('#transaction-total');
    const breakdown = $('#transaction-breakdown');
    const readinessOutput = $('#transaction-readiness');
    const productsMessage = $('#transaction-products-message');
    const message = $('#transaction-message');
    const addButton = $('#add-transaction-item');
    const submitButton = $('#transaction-submit');
    const promoForm = $('#promo-form');
    const promoBody = $('#promo-table-body');
    const promoMessage = $('#promo-message');

    const state = { products: [], quote: null, quoteVersion: 0, busy: false, promos: [], lastReceipt: null };
    const rupiah = value => window.MINIPOS_FORMAT.idr(value ?? 0);
    const codeValue = window.MINIPOS_FORMAT.codeValue;
    const codeLabel = window.MINIPOS_FORMAT.codeLabel;
    const text = (target, value, error = false) => { target.textContent = value; target.style.color = error ? '#b42318' : ''; };
    const safe = value => String(value ?? '').replace(/[&<>"']/g, char => ({ '&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;' })[char]);
    const isTrue = value => value === true || Number(value) === 1;

    if (!api || typeof api.apiRequest !== 'function') {
      text(message, 'API client belum tersedia.', true);
      return;
    }
    try { const auth = await window.MINIPOS_AUTH_READY; if (!auth) return; } catch { return; }

    const selectedRows = () => [...list.querySelectorAll('.transaction-row')];
    const collectCart = () => {
      const items = [], seen = new Set();
      for (const row of selectedRows()) {
        const idText = row.querySelector('[name="product_id"]').value;
        const qtyText = row.querySelector('[name="quantity"]').value;
        if (!idText || !qtyText) return { error: 'Pilih barang dan isi jumlah pada setiap baris.' };
        const id = Number(idText), quantity = Number(qtyText);
        if (!Number.isSafeInteger(id) || id < 1 || !Number.isSafeInteger(quantity) || quantity < 1 || quantity > 4294967295) return { error: 'ID barang atau jumlah tidak valid.' };
        if (seen.has(id)) return { error: 'Barang yang sama sudah ada. Ubah jumlah pada baris yang sama.' };
        seen.add(id); items.push({ product_id: id, quantity });
      }
      return items.length ? { items } : { error: 'Keranjang masih kosong.' };
    };

    const updateRowInfo = row => {
      const id = row.querySelector('[name="product_id"]').value;
      const info = row.querySelector('[data-product-info]');
      const product = state.products.find(item => String(item.id) === id);
      if (!product) { info.textContent = 'Pilih barang aktif.'; return; }
      const original = Number(product.original_price ?? product.price);
      const finalPrice = Number(product.final_price ?? product.price);
      const promo = Number(product.promo_percent || 0);
      info.textContent = promo > 0
        ? `${rupiah(original)} → ${rupiah(finalPrice)} (${promo}% promo) · stok ${product.stock}`
        : `${rupiah(original)} per unit · stok ${product.stock}`;
    };

    const addRow = () => {
      const row = document.createElement('div'); row.className = 'transaction-row';
      const productLabel = document.createElement('label'); productLabel.className = 'product-field'; productLabel.append(document.createTextNode('Barang'));
      const select = document.createElement('select'); select.name = 'product_id'; select.required = true;
      const placeholder = document.createElement('option'); placeholder.value = ''; placeholder.textContent = 'Pilih barang...'; select.append(placeholder);
      state.products.forEach(product => {
        const option = document.createElement('option'); option.value = String(product.id);
        const promo = Number(product.promo_percent || 0);
        option.textContent = `${codeLabel(product.product_code, product.name)} · ${rupiah(product.final_price ?? product.price)}${promo > 0 ? ` (${promo}% promo)` : ''} · stok ${product.stock}`;
        option.disabled = Number(product.stock) < 1; select.append(option);
      });
      const info = document.createElement('small'); info.className = 'transaction-row-info'; info.dataset.productInfo = ''; info.textContent = 'Harga akhir dan promo akan dihitung ulang oleh server.';
      productLabel.append(select, info);
      const quantityLabel = document.createElement('label'); quantityLabel.append(document.createTextNode('Jumlah'));
      const quantity = document.createElement('input'); quantity.name = 'quantity'; quantity.type = 'number'; quantity.min = '1'; quantity.max = '4294967295'; quantity.step = '1'; quantity.inputMode = 'numeric'; quantity.placeholder = 'Qty'; quantity.required = true; quantityLabel.append(quantity);
      const remove = document.createElement('button'); remove.className = 'button button-quiet'; remove.type = 'button'; remove.textContent = 'Hapus';
      remove.addEventListener('click', () => { row.remove(); if (!selectedRows().length) addRow(); void recalculate(); });
      select.addEventListener('change', () => { updateRowInfo(row); void recalculate(); });
      quantity.addEventListener('input', () => void recalculate());
      row.append(productLabel, quantityLabel, remove); list.append(row);
    };

    const renderBreakdown = quote => {
      const entries = [
        ['Subtotal setelah promo', rupiah(quote.subtotal)],
        ['Potongan promo', rupiah(quote.discount_total)],
        [`PPN (${quote.tax_percent}%)`, rupiah(quote.tax_amount)],
        ['Total dibayar', rupiah(quote.total)],
      ];
      breakdown.replaceChildren();
      entries.forEach(([label, value]) => {
        const wrapper = document.createElement('div'), term = document.createElement('dt'), amount = document.createElement('dd');
        term.textContent = label; amount.textContent = value; wrapper.append(term, amount); breakdown.append(wrapper);
      });
    };

    const recalculate = async () => {
      const version = ++state.quoteVersion; state.quote = null; submitButton.disabled = true;
      const cart = collectCart();
      if (cart.error) { totalOutput.textContent = '—'; renderBreakdown({ subtotal:0,discount_total:0,tax_percent:'0',tax_amount:0,total:0 }); text(readinessOutput, cart.error); return; }
      text(readinessOutput, 'Memeriksa stok, batch FEFO, HPP, promo, dan PPN...');
      try {
        const response = await api.apiRequest('transactions.calculate', { method: 'POST', body: { items: cart.items } });
        if (version !== state.quoteVersion) return;
        const quote = response.data; state.quote = quote;
        totalOutput.textContent = rupiah(quote.total); renderBreakdown(quote);
        if (isTrue(quote.is_ready)) { text(readinessOutput, 'Barang tersedia, HPP lengkap, harga promo dan PPN sudah dihitung server.'); submitButton.disabled = state.busy; }
        else if (Number(quote.items_found) !== Number(quote.items_requested)) text(readinessOutput, 'Salah satu barang tidak ditemukan atau sudah nonaktif.', true);
        else if (Number(quote.items_priced) !== Number(quote.items_requested)) text(readinessOutput, 'Harga barang tidak valid.', true);
        else if (Number(quote.items_in_stock) !== Number(quote.items_requested)) text(readinessOutput, 'Stok batch aktif tidak mencukupi. Periksa stok dan tanggal kedaluwarsa.', true);
        else if (Number(quote.items_costed) !== Number(quote.items_requested)) text(readinessOutput, 'Batch belum memiliki HPP. Catat stok masuk atau valuasi saldo awal terlebih dahulu.', true);
        else text(readinessOutput, 'Total berada di luar rentang nominal aplikasi.', true);
      } catch (error) {
        if (version !== state.quoteVersion) return;
        totalOutput.textContent = '—'; text(readinessOutput, error.message || 'Gagal menghitung total.', true);
      }
    };

    async function loadProducts() {
      text(productsMessage, 'Memuat barang aktif...');
      try {
        const response = await api.apiRequest('products.list', { query: { status:'active' } });
        if (!Array.isArray(response.data)) throw new Error('Format daftar barang tidak valid.');
        state.products = response.data.slice().sort((a, b) => Number(b.id) - Number(a.id));
        const select = $('#promo-product'); select.replaceChildren();
        const choose = document.createElement('option'); choose.value = ''; choose.textContent = 'Pilih barang'; select.append(choose);
        state.products.forEach(product => { const option = document.createElement('option'); option.value = String(product.id); option.textContent = `${codeLabel(product.product_code, product.name)}`; select.append(option); });
        list.replaceChildren(); addRow();
        addButton.disabled = state.products.length === 0;
        if (!state.products.length) { const empty = document.createElement('p'); empty.className='transaction-empty'; empty.textContent='Belum ada barang aktif. Tambahkan barang terlebih dahulu.'; list.append(empty); }
        text(productsMessage, `${state.products.length} barang aktif tersedia.`);
      } catch (error) { text(productsMessage, error.message || 'Gagal memuat barang.', true); addButton.disabled = true; }
    }

    async function loadTax() {
      try {
        const response = await api.apiRequest('tax.current'); const tax = response.data || {};
        const active = isTrue(tax.is_active);
        $('#tax-percent').value = active ? tax.tax_percent : '0';
        text($('#tax-current-status'), active ? `PPN aktif ${tax.tax_percent}% · pengaturan #${codeValue(tax.id)}. Tarif ini berlaku untuk transaksi baru.` : 'PPN belum aktif. Transaksi baru menggunakan tarif 0%.');
      } catch (error) { text($('#tax-current-status'), error.message || 'Gagal memuat PPN.', true); }
    }

    async function loadPromos() {
      try {
        const response = await api.apiRequest('promos.list', { query: { filter:'all' } });
        state.promos = (Array.isArray(response.data) ? response.data : []).slice().sort((a, b) => Number(b.id) - Number(a.id));
        promoBody.replaceChildren();
        state.promos.forEach(promo => {
          const tr = document.createElement('tr');
          [promo.id, promo.product_name, `${promo.discount_percent}%`, promo.starts_at, promo.ends_at, promo.status].forEach(value => { const td=document.createElement('td'); td.textContent=String(value ?? '—'); tr.append(td); });
          const action = document.createElement('td'), group = document.createElement('div'); group.className='promo-actions';
          if (promo.is_active && promo.status !== 'Tidak berlaku lagi') { const edit=document.createElement('button'); edit.type='button'; edit.className='button button-secondary'; edit.textContent='Ubah'; edit.dataset.action='edit'; edit.dataset.id=String(promo.id); group.append(edit); }
          if (isTrue(promo.is_active)) { const stop=document.createElement('button'); stop.type='button'; stop.className='button button-quiet'; stop.textContent='Hentikan'; stop.dataset.action='stop'; stop.dataset.id=String(promo.id); group.append(stop); }
          action.append(group); tr.append(action); promoBody.append(tr);
        });
        if (!state.promos.length) { const tr=document.createElement('tr'),td=document.createElement('td'); td.colSpan=7;td.textContent='Belum ada data promo.';tr.append(td);promoBody.append(tr); }
        text(promoMessage, `${state.promos.length} promo tercatat. Promo aktif berakhir otomatis pada tanggal akhir.`);
      } catch (error) { text(promoMessage, error.message || 'Gagal memuat promo.', true); }
    }

    function resetPromoForm() {
      promoForm.reset(); promoForm.elements.id.value=''; promoForm.elements.duration_days.value='7'; promoForm.elements.product_id.disabled=false; $('#promo-save').textContent='Buat Promo'; $('#promo-cancel-edit').hidden=true;
    }

    $('#tax-form').addEventListener('submit', async event => {
      event.preventDefault();
      const value=Number($('#tax-percent').value);
      if (!Number.isFinite(value) || value<0 || value>100) { text($('#tax-current-status'),'Tarif PPN harus 0–100%.',true);return; }
      try { await api.apiRequest('tax.set',{method:'POST',body:{tax_percent:value}}); await loadTax(); text(message,'Pengaturan PPN berhasil disimpan untuk transaksi baru.'); }
      catch(error){ text($('#tax-current-status'),error.message||'Gagal menyimpan PPN.',true); }
    });
    $('#tax-disable').addEventListener('click', async () => {
      if (!window.confirm('Nonaktifkan PPN untuk transaksi baru? Transaksi lama tetap menyimpan nilai PPN saat dibuat.')) return;
      try { await api.apiRequest('tax.delete',{method:'POST',body:{}}); await loadTax(); text(message,'PPN dinonaktifkan.'); }
      catch(error){ text($('#tax-current-status'),error.message||'Gagal menonaktifkan PPN.',true); }
    });

    promoForm.addEventListener('submit', async event => {
      event.preventDefault();
      const id=promoForm.elements.id.value, productId=Number(promoForm.elements.product_id.value), percent=Number(promoForm.elements.discount_percent.value), days=Number(promoForm.elements.duration_days.value);
      if (!productId || !Number.isFinite(percent) || percent<=0 || percent>100 || !Number.isInteger(days) || days<1 || days>3650) { text(promoMessage,'Barang, diskon 0–100%, dan durasi 1–3650 hari wajib diisi dengan benar.',true);return; }
      const body={discount_percent:percent,duration_days:days}; if(id) body.id=Number(id); else body.product_id=productId;
      try { await api.apiRequest(id?'promos.update':'promos.create',{method:'POST',body}); resetPromoForm(); await Promise.all([loadPromos(),loadProducts()]); await recalculate(); }
      catch(error){ text(promoMessage,error.message||'Gagal menyimpan promo.',true); }
    });
    $('#promo-cancel-edit').addEventListener('click',resetPromoForm);
    $('#promo-refresh').addEventListener('click',loadPromos);
    promoBody.addEventListener('click', async event => {
      const button=event.target.closest('button[data-action]'); if(!button)return;
      const promo=state.promos.find(item=>String(item.id)===button.dataset.id); if(!promo)return;
      if(button.dataset.action==='edit') {
        promoForm.elements.id.value=promo.id; promoForm.elements.product_id.value=String(promo.product_id); promoForm.elements.product_id.disabled=true; promoForm.elements.discount_percent.value=promo.discount_percent;
        promoForm.elements.duration_days.value='7'; $('#promo-save').textContent='Simpan Perubahan'; $('#promo-cancel-edit').hidden=false;
        promoForm.scrollIntoView({behavior:'smooth',block:'center'}); return;
      }
      if(button.dataset.action==='stop' && window.confirm(`Hentikan promo ${promo.discount_percent}% untuk ${promo.product_name}?`)) {
        try { await api.apiRequest('promos.delete',{method:'POST',body:{id:Number(promo.id)}}); await Promise.all([loadPromos(),loadProducts()]); await recalculate(); }
        catch(error){ text(promoMessage,error.message||'Gagal menghentikan promo.',true); }
      }
    });

    addButton.addEventListener('click',()=>{addRow();void recalculate();});
    const receiptDialog = $('#sale-receipt-dialog');
    const receiptContent = $('#sale-receipt-content');
    const addReceiptRow = (parent, label, value, className = '') => {
      const row = document.createElement('div');
      row.className = `receipt-total-row${className ? ` ${className}` : ''}`;
      const left = document.createElement('span');
      const right = document.createElement('strong');
      left.textContent = label;
      right.textContent = value;
      row.append(left, right);
      parent.append(row);
    };
    const addReceiptRule = parent => {
      const rule = document.createElement('div');
      rule.className = 'receipt-rule';
      rule.setAttribute('aria-hidden', 'true');
      rule.textContent = '----------------------------------------';
      parent.append(rule);
    };
    const showReceipt = detail => {
      state.lastReceipt = detail;
      receiptContent.replaceChildren();

      const addText = (className, value) => {
        const node = document.createElement('div');
        node.className = className;
        node.textContent = value;
        receiptContent.append(node);
        return node;
      };
      addText('receipt-brand', 'MINI MART');
      addText('receipt-subtitle', 'POINT OF SALE  |  STRUK PEMBAYARAN');
      addText('receipt-store-note', 'BUKTI TRANSAKSI PENJUALAN');
      addReceiptRule(receiptContent);

      const meta = document.createElement('div');
      meta.className = 'receipt-meta';
      [
        ['No. Struk', codeValue(detail.invoice_number)],
        ['Tanggal', detail.created_at],
        ['Kasir', detail.cashier || 'Admin'],
      ].forEach(([label, value]) => {
        const term = document.createElement('span');
        const content = document.createElement('strong');
        term.textContent = label;
        content.textContent = label === 'No. Struk' ? codeValue(value) : String(value ?? '—');
        meta.append(term, content);
      });
      receiptContent.append(meta);
      addReceiptRule(receiptContent);

      const itemHeading = document.createElement('div');
      itemHeading.className = 'receipt-section-label';
      itemHeading.textContent = 'DAFTAR BARANG';
      receiptContent.append(itemHeading);

      const items = document.createElement('div');
      items.className = 'receipt-items';
      let itemCount = 0;
      let originalTotal = 0;
      (detail.items || []).forEach(item => {
        const quantity = Number(item.quantity || 0);
        const originalPrice = Number(item.original_unit_price ?? item.unit_price ?? 0);
        itemCount += quantity;
        originalTotal += originalPrice * quantity;
        const block = document.createElement('div');
        block.className = 'receipt-item';
        const name = document.createElement('div');
        name.className = 'receipt-item-name';
        name.textContent = codeLabel(item.product_code, item.name);
        const line = document.createElement('div');
        line.className = 'receipt-item-line';
        const calculation = document.createElement('span');
        calculation.textContent = `${quantity} x ${rupiah(item.unit_price)}`;
        const amount = document.createElement('strong');
        amount.textContent = rupiah(item.subtotal);
        line.append(calculation, amount);
        block.append(name, line);
        const promo = Number(item.promo_percent || 0);
        const discount = Number(item.discount_subtotal || 0);
        if (promo > 0 && discount > 0) {
          const promoInfo = document.createElement('div');
          promoInfo.className = 'receipt-item-meta';
          promoInfo.textContent = `PROMO ${promo}%  HEMAT ${rupiah(discount)}`;
          block.append(promoInfo);
        }
        items.append(block);
      });
      receiptContent.append(items);
      addReceiptRule(receiptContent);

      const totals = document.createElement('div');
      totals.className = 'receipt-totals';
      addReceiptRow(totals, 'Total Item', String(itemCount));
      if (Number(detail.discount_total || 0) > 0) {
        addReceiptRow(totals, 'Total Harga Normal', rupiah(originalTotal));
        addReceiptRow(totals, 'Total Disc.', rupiah(detail.discount_total));
      }
      addReceiptRow(totals, 'Total Belanja', rupiah(detail.subtotal));
      if (Number(detail.tax_percent || 0) > 0) {
        addReceiptRow(totals, 'DPP', rupiah(detail.subtotal));
        addReceiptRow(totals, `PPN ${detail.tax_percent}%`, rupiah(detail.tax_amount));
      }
      addReceiptRow(totals, 'TOTAL BAYAR', rupiah(detail.total), 'receipt-total-grand');
      addReceiptRow(totals, 'Uang diterima', rupiah(detail.paid));
      addReceiptRow(totals, 'Kembalian', rupiah(detail.change_amount), 'receipt-change');
      receiptContent.append(totals);
      addReceiptRule(receiptContent);
      addText('receipt-thanks', 'TERIMA KASIH ATAS KUNJUNGAN ANDA');
      addText('receipt-footnote', 'Simpan struk ini sebagai bukti pembayaran.');
      addText('receipt-footnote receipt-system-note', 'MINI MART  |  POINT OF SALE SYSTEM');

      if (!receiptDialog.open) {
        if (typeof receiptDialog.showModal === 'function') receiptDialog.showModal();
        else receiptDialog.setAttribute('open', '');
      }
    };

    const pdfSafe = value => String(value ?? '')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[×·•]/g, 'x')
      .replace(/[–—]/g, '-')
      .replace(/[^\x20-\x7E]/g, '');

    const pdfEscape = value => pdfSafe(value)
      .replace(/\\/g, '\\\\')
      .replace(/\(/g, '\\(')
      .replace(/\)/g, '\\)');

    const downloadReceiptPdf = detail => {
      if (!detail) return;
      const pageWidth = 226.77; // 80 mm thermal roll
      const marginX = 13;
      const usableWidth = pageWidth - marginX * 2;
      const lines = [];
      const add = (text, options = {}) => lines.push({
        type: 'text', text: pdfSafe(text), size: options.size || 8.2,
        bold: Boolean(options.bold), align: options.align || 'left', gap: options.gap ?? 3.5,
      });
      const pair = (label, value, options = {}) => lines.push({
        type: 'pair', label: pdfSafe(label), value: pdfSafe(value),
        size: options.size || 8.0, bold: Boolean(options.bold), gap: options.gap ?? 3.5,
      });
      const rule = () => lines.push({ type: 'rule', gap: 10 });
      const wrap = (value, maxChars = 39) => {
        const words = pdfSafe(value).split(/\s+/).filter(Boolean);
        const rows = [];
        let row = '';
        for (const word of words) {
          if (!row) { row = word; continue; }
          if ((row + ' ' + word).length <= maxChars) row += ' ' + word;
          else { rows.push(row); row = word; }
        }
        if (row) rows.push(row);
        return rows.length ? rows : ['-'];
      };

      const items = Array.isArray(detail.items) ? detail.items : [];
      const totalItems = items.reduce((sum, item) => sum + Number(item.quantity || 0), 0);
      const originalTotal = items.reduce((sum, item) => sum + Number(item.original_unit_price ?? item.unit_price ?? 0) * Number(item.quantity || 0), 0);

      add('MINI MART', { size: 13, bold: true, align: 'center', gap: 3 });
      add('POINT OF SALE', { size: 8, bold: true, align: 'center', gap: 2 });
      add('STRUK PEMBAYARAN', { size: 8, bold: true, align: 'center', gap: 3 });
      add('BUKTI TRANSAKSI PENJUALAN', { size: 7.5, align: 'center', gap: 5 });
      rule();
      pair('No. Struk', codeValue(detail.invoice_number), { size: 7.5 });
      pair('Tanggal', detail.created_at || '-', { size: 7.5 });
      pair('Kasir', detail.cashier || 'Admin', { size: 7.5 });
      rule();
      add('DAFTAR BARANG', { size: 8, bold: true, gap: 4 });
      items.forEach(item => {
        wrap(codeLabel(item.product_code, item.name), 39)
          .forEach((row, index) => add(row, { bold: true, size: 8, gap: index === 0 ? 1.8 : 1.2 }));
        pair(`${Number(item.quantity || 0)} x ${rupiah(item.unit_price)}`, rupiah(item.subtotal), { size: 7.7, gap: 3 });
        const promo = Number(item.promo_percent || 0);
        const discount = Number(item.discount_subtotal || 0);
        if (promo > 0 && discount > 0) add(`PROMO ${promo}%  HEMAT ${rupiah(discount)}`, { size: 7, gap: 3 });
      });
      rule();
      pair('Total Item', String(totalItems));
      if (Number(detail.discount_total || 0) > 0) {
        pair('Total Harga Normal', rupiah(originalTotal));
        pair('Total Disc.', rupiah(detail.discount_total));
      }
      pair('Total Belanja', rupiah(detail.subtotal));
      if (Number(detail.tax_percent || 0) > 0) {
        pair('DPP', rupiah(detail.subtotal));
        pair(`PPN ${detail.tax_percent}%`, rupiah(detail.tax_amount));
      }
      rule();
      pair('TOTAL BAYAR', rupiah(detail.total), { size: 9.5, bold: true, gap: 5 });
      pair('Uang diterima', rupiah(detail.paid), { size: 8 });
      pair('Kembalian', rupiah(detail.change_amount), { size: 8, bold: true, gap: 5 });
      rule();
      add('TERIMA KASIH ATAS KUNJUNGAN ANDA', { size: 7.3, bold: true, align: 'center', gap: 3 });
      add('Simpan struk ini sebagai bukti pembayaran.', { size: 6.8, align: 'center', gap: 2 });
      add('MINI MART  |  POINT OF SALE SYSTEM', { size: 6.8, align: 'center', gap: 2 });

      const topMargin = 18;
      const bottomMargin = 18;
      const contentHeight = lines.reduce((sum, line) => sum + (line.type === 'rule' ? line.gap : line.size + line.gap), 0);
      const pageHeight = Math.max(300, Math.ceil(contentHeight + topMargin + bottomMargin));
      let y = pageHeight - topMargin;
      const commands = ['0.05 0.05 0.05 rg'];
      for (const line of lines) {
        if (line.type === 'rule') {
          y -= 4;
          commands.push(`[1.4 2.1] 0 d 0.25 w ${marginX} ${y.toFixed(2)} m ${pageWidth - marginX} ${y.toFixed(2)} l S [] 0 d`);
          y -= Math.max(5, line.gap - 4);
          continue;
        }
        const font = line.bold ? 'F2' : 'F1';
        const charWidth = line.size * 0.6; // PDF Courier is fixed-width.
        if (line.type === 'pair') {
          const maxChars = Math.floor(usableWidth / charWidth);
          let label = line.label;
          const value = line.value;
          if (label.length + value.length + 1 > maxChars) {
            const labelLimit = Math.max(3, maxChars - value.length - 1);
            label = label.length > labelLimit ? `${label.slice(0, Math.max(1, labelLimit - 2))}..` : label;
          }
          const valueWidth = value.length * charWidth;
          const valueX = Math.max(marginX + charWidth * (label.length + 1), pageWidth - marginX - valueWidth);
          commands.push(`BT /${font} ${line.size} Tf 1 0 0 1 ${marginX} ${y.toFixed(2)} Tm (${pdfEscape(label)}) Tj ET`);
          commands.push(`BT /${font} ${line.size} Tf 1 0 0 1 ${valueX.toFixed(2)} ${y.toFixed(2)} Tm (${pdfEscape(value)}) Tj ET`);
        } else {
          const textWidth = line.text.length * charWidth;
          let x = marginX;
          if (line.align === 'center') x = Math.max(marginX, (pageWidth - textWidth) / 2);
          if (line.align === 'right') x = Math.max(marginX, pageWidth - marginX - textWidth);
          commands.push(`BT /${font} ${line.size} Tf 1 0 0 1 ${x.toFixed(2)} ${y.toFixed(2)} Tm (${pdfEscape(line.text)}) Tj ET`);
        }
        y -= line.size + line.gap;
      }

      const stream = commands.join('\n');
      const objects = [
        '<< /Type /Catalog /Pages 2 0 R >>',
        '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
        `<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pageWidth.toFixed(2)} ${pageHeight}] /Resources << /Font << /F1 4 0 R /F2 5 0 R >> >> /Contents 6 0 R >>`,
        '<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>',
        '<< /Type /Font /Subtype /Type1 /BaseFont /Courier-Bold >>',
        `<< /Length ${stream.length} >>\nstream\n${stream}\nendstream`,
      ];
      let pdf = '%PDF-1.4\n';
      const offsets = [0];
      objects.forEach((object, index) => {
        offsets.push(pdf.length);
        pdf += `${index + 1} 0 obj\n${object}\nendobj\n`;
      });
      const xrefOffset = pdf.length;
      pdf += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n`;
      for (let index = 1; index < offsets.length; index += 1) {
        pdf += `${String(offsets[index]).padStart(10, '0')} 00000 n \n`;
      }
      pdf += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${xrefOffset}\n%%EOF`;

      const blob = new Blob([pdf], { type: 'application/pdf' });
      const url = URL.createObjectURL(blob);
      const anchor = document.createElement('a');
      anchor.href = url;
      anchor.download = `Struk-${pdfSafe(codeValue(detail.invoice_number)).replace(/[^A-Za-z0-9_-]/g, '-')}.pdf`;
      document.body.append(anchor);
      anchor.click();
      anchor.remove();
      window.setTimeout(() => URL.revokeObjectURL(url), 1500);
    };
    const closeReceipt = () => { if (receiptDialog.open) receiptDialog.close(); };
    $('#receipt-close').addEventListener('click', closeReceipt);
    $('#receipt-done').addEventListener('click', closeReceipt);
    const receiptActions = receiptDialog?.querySelector('.receipt-actions');
    let downloadButton = $('#receipt-download');
    let printButton = $('#receipt-print');
    if (!downloadButton && receiptActions) {
      downloadButton = document.createElement('button');
      downloadButton.id = 'receipt-download';
      downloadButton.type = 'button';
      downloadButton.className = 'button button-secondary';
      downloadButton.textContent = '↓ Unduh PDF';
      receiptActions.prepend(downloadButton);
    }
    if (!printButton && receiptActions) {
      printButton = document.createElement('button');
      printButton.id = 'receipt-print';
      printButton.type = 'button';
      printButton.className = 'button button-primary';
      printButton.textContent = 'Cetak Struk';
      receiptActions.append(printButton);
    }
    if (downloadButton && printButton && printButton.previousElementSibling !== downloadButton) printButton.parentElement.insertBefore(downloadButton, printButton);
    downloadButton?.addEventListener('click', () => downloadReceiptPdf(state.lastReceipt));
    printButton?.addEventListener('click', () => window.print());

    form.addEventListener('submit',async event=>{
      event.preventDefault(); if(state.busy)return;
      const cart=collectCart(); if(cart.error){text(message,cart.error,true);return;}
      const paid=Number(paidInput.value); if(!Number.isSafeInteger(paid)||paid<0){text(message,'Uang diterima harus berupa Rupiah bulat yang valid.',true);return;}
      if(!state.quote||!isTrue(state.quote.is_ready)){text(message,'Keranjang belum siap. Periksa stok/HPP dan hitung ulang.',true);return;}
      if(paid<Number(state.quote.total)){text(message,`Pembayaran kurang ${rupiah(Number(state.quote.total)-paid)}.`,true);return;}
      state.busy=true;submitButton.disabled=true;text(message,'Menyimpan transaksi dan mengunci batch stok...');
      try {
        const response=await api.apiRequest('transactions.create',{method:'POST',body:{paid,items:cart.items}}); const sale=response.data;
        text(message,`Transaksi ${codeValue(sale.invoice_number)} berhasil disimpan. Struk pembayaran siap dicetak.`);
        try {
          const detailResponse = await api.apiRequest('history.detail', { query: { id: sale.id } });
          showReceipt(detailResponse.data);
        } catch (receiptError) {
          text(message,`Transaksi ${codeValue(sale.invoice_number)} sudah berhasil, tetapi detail struk belum dapat dimuat: ${receiptError.message || 'kesalahan API'}. Periksa menu Riwayat Transaksi.`,true);
        }
        paidInput.value=''; list.replaceChildren(); await Promise.all([loadProducts(),loadPromos()]);
      } catch(error){ text(message,error.message||'Transaksi gagal disimpan. Tidak ada perubahan stok yang seharusnya diterapkan.',true); }
      finally { state.busy=false; await recalculate(); }
    });

    await loadProducts();
    await Promise.all([loadTax(),loadPromos()]);
    if(state.products.length) await recalculate();
  });
})();
