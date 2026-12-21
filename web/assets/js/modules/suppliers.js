/* MINI MART v6.7 Supplier and batch directory UI. Business rules remain in Bash. */
(() => {
  'use strict';

  document.addEventListener('DOMContentLoaded', async () => {
    if (document.body?.dataset.page !== 'suppliers') return;
    const api = window.MINIPOS_API;
    const $ = selector => document.querySelector(selector);
    const suppliersBody = $('#suppliers-table-body');
    const suppliersEmpty = $('#suppliers-empty');
    const suppliersMessage = $('#suppliers-message');
    const searchInput = $('#supplier-search');
    const statusInput = $('#supplier-status-filter');
    const supplierDialog = $('#supplier-dialog');
    const supplierForm = $('#supplier-form');
    const supplierFormMessage = $('#supplier-form-message');
    const supplierSave = $('#supplier-save');
    const supplierDetailDialog = $('#supplier-detail-dialog');
    const supplierDetailGrid = $('#supplier-detail-grid');
    const receiptsBody = $('#supplier-receipts-body');
    const receiptsEmpty = $('#supplier-receipts-empty');

    const batchesBody = $('#batches-table-body');
    const batchesEmpty = $('#batches-empty');
    const batchesMessage = $('#batches-message');
    const batchSearch = $('#batch-search');
    const batchSupplier = $('#batch-supplier-filter');
    const batchFrom = $('#batch-date-from');
    const batchTo = $('#batch-date-to');
    const batchStatus = $('#batch-status-filter');
    const batchDetailDialog = $('#batch-detail-dialog');
    const batchDetailGrid = $('#batch-detail-grid');
    const batchMovementsBody = $('#batch-movements-body');
    const batchMovementsEmpty = $('#batch-movements-empty');

    const supplierById = new Map();
    const batchById = new Map();
    let supplierRows = [];
    let batchRows = [];
    let searchTimer = null;
    let batchSearchTimer = null;
    let busy = false;

    const setMessage = (node, text, error = false) => {
      if (!node) return;
      node.textContent = text;
      node.style.color = error ? 'var(--danger)' : '';
    };
    const count = value => new Intl.NumberFormat('id-ID').format(Number(value || 0));
    const money = value => window.MINIPOS_FORMAT.idr(value ?? 0);
    const codeValue = window.MINIPOS_FORMAT.codeValue;
    const codeLabel = window.MINIPOS_FORMAT.codeLabel;
    const cell = (row, value, className = '') => {
      const td = document.createElement('td');
      if (className) td.className = className;
      td.textContent = String(value ?? '—');
      row.append(td);
      return td;
    };
    const button = (label, action, cls = 'button-secondary') => {
      const node = document.createElement('button');
      node.type = 'button'; node.className = `button ${cls}`;
      node.dataset.action = action; node.textContent = label;
      return node;
    };
    const statusLabel = status => ({
      available: ['Tersedia', 'available'], expiring: ['Segera expired', 'expiring'],
      expired: ['Kedaluwarsa', 'expired'], depleted: ['Habis', 'depleted'],
    }[status] || ['Tidak diketahui', '']);

    function switchView(view) {
      const batches = view === 'batches';
      $('#batch-directory-panel').hidden = !batches;
      $('#supplier-directory-panel').hidden = batches;
      document.querySelectorAll('[data-section-view]').forEach(tab => {
        const selected = tab.dataset.sectionView === view;
        tab.setAttribute('aria-selected', String(selected));
        tab.classList.toggle('button-primary', selected);
        tab.classList.toggle('button-secondary', !selected);
      });
    }

    function renderSuppliers(rows) {
      suppliersBody.replaceChildren(); supplierById.clear();
      rows.forEach(supplier => {
        supplierById.set(String(supplier.id), supplier);
        const row = document.createElement('tr');
        row.dataset.supplierId = String(supplier.id);
        cell(row, codeValue(supplier.id));
        cell(row, codeValue(supplier.supplier_code));
        cell(row, codeValue(supplier.name));
        cell(row, supplier.contact_person || '—');
        cell(row, supplier.phone || '—');
        cell(row, count(supplier.batch_count), 'numeric');
        cell(row, count(supplier.received_units), 'numeric');
        const statusCell = document.createElement('td');
        const badge = document.createElement('span');
        badge.className = `supplier-status${Number(supplier.is_active) === 1 ? '' : ' inactive'}`;
        badge.textContent = Number(supplier.is_active) === 1 ? 'Aktif' : 'Nonaktif';
        statusCell.append(badge); row.append(statusCell);
        const actionCell = document.createElement('td'); actionCell.className = 'numeric';
        const actions = document.createElement('div'); actions.className = 'supplier-actions';
        actions.append(button('Detail', 'detail'), button('Ubah', 'edit', 'button-quiet'));
        actions.append(Number(supplier.is_active) === 1
          ? button('Nonaktifkan', 'deactivate', 'button-danger')
          : button('Aktifkan', 'activate', 'button-primary'));
        actionCell.append(actions); row.append(actionCell); suppliersBody.append(row);
      });
      suppliersEmpty.hidden = rows.length > 0;
    }

    async function loadSuppliers() {
      setMessage(suppliersMessage, 'Memuat daftar supplier...');
      try {
        const response = await api.apiRequest('suppliers.list', { query: { status: statusInput.value, search: searchInput.value.trim() } });
        if (!Array.isArray(response.data)) throw new Error('Format daftar supplier tidak valid.');
        supplierRows = response.data.slice().sort((a, b) => Number(b.id) - Number(a.id));
        renderSuppliers(supplierRows);
        setMessage(suppliersMessage, `${count(supplierRows.length)} supplier ditampilkan.`);
      } catch (error) {
        supplierRows = []; renderSuppliers([]); setMessage(suppliersMessage, error.message || 'Gagal memuat supplier.', true);
      }
    }

    async function loadSupplierFilter() {
      try {
        const response = await api.apiRequest('suppliers.list', { query: { status: 'all' } });
        const options = (Array.isArray(response.data) ? response.data : []).slice().sort((a, b) => Number(b.id) - Number(a.id));
        $('#supplier-active-count').textContent = count(options.filter(item => Number(item.is_active) === 1).length);
        batchSupplier.replaceChildren(new Option('Semua pemasok', 'all'), new Option('Tanpa pemasok (historis)', 'none'));
        options.forEach(s => batchSupplier.add(new Option(codeLabel(s.supplier_code, s.name), String(s.id))));
      } catch (error) {
        setMessage(batchesMessage, error.message || 'Filter pemasok gagal dimuat.', true);
      }
    }

    function renderBatches(rows) {
      batchesBody.replaceChildren(); batchById.clear();
      const ordered = rows.slice().sort((a, b) => Number(b.id) - Number(a.id));
      $('#supplier-batch-count').textContent = count(ordered.length);
      $('#supplier-unit-count').textContent = count(ordered.reduce((sum, item) => sum + Number(item.quantity_received || 0), 0));
      $('#batch-purchase-total').textContent = money(ordered.reduce((sum, item) => sum + Number(item.purchase_value || 0), 0));
      ordered.forEach(batch => {
        batchById.set(String(batch.id), batch);
        const row = document.createElement('tr'); row.dataset.batchId = String(batch.id);
        cell(row, codeValue(batch.id));
        const codeCell = document.createElement('td');
        const code = button(codeValue(batch.batch_code), 'batch-detail', 'batch-code-link');
        code.classList.add('batch-cell-primary');
        code.title = 'Buka detail batch';
        code.setAttribute('aria-label', `Buka detail batch ${codeValue(batch.batch_code)}`);
        const idline = document.createElement('small'); idline.className = 'batch-cell-secondary'; idline.textContent = `ID batch ${codeValue(batch.id)}`;
        codeCell.append(code, idline); row.append(codeCell);
        const productCell = document.createElement('td');
        const product = document.createElement('strong'); product.className = 'batch-cell-primary'; product.textContent = codeLabel(batch.product_code, batch.product_name);
        const productSub = document.createElement('small'); productSub.className = 'batch-cell-secondary'; productSub.textContent = `Barang ID ${codeValue(batch.product_id)}`;
        productCell.append(product, productSub); row.append(productCell);
        cell(row, batch.supplier_id == null ? 'Tidak tercatat (historis)' : codeLabel(batch.supplier_code, batch.supplier_name));
        cell(row, `${count(batch.quantity_received)} unit`, 'numeric');
        cell(row, `${count(batch.quantity_remaining)} unit`, 'numeric');
        cell(row, money(batch.unit_cost), 'numeric');
        cell(row, money(batch.purchase_value), 'numeric');
        cell(row, batch.received_at || '—');
        cell(row, batch.expires_on || 'Tanpa expired');
        const statusCell = document.createElement('td');
        const [label, cls] = statusLabel(batch.status);
        const badge = document.createElement('span'); badge.className = `batch-state ${cls}`; badge.textContent = label;
        statusCell.append(badge); row.append(statusCell);
        batchesBody.append(row);
      });
      batchesEmpty.hidden = ordered.length > 0;
    }

    async function loadBatches() {
      setMessage(batchesMessage, 'Memuat seluruh batch persediaan...');
      try {
        const query = {
          supplier_id: batchSupplier.value || 'all',
          date_from: batchFrom.value,
          date_to: batchTo.value,
          status: batchStatus.value || 'all',
          search: batchSearch.value.trim(),
          limit: 5000,
        };
        const response = await api.apiRequest('inventory.batches', { query });
        if (!Array.isArray(response.data)) throw new Error('Format direktori batch tidak valid.');
        batchRows = response.data.slice().sort((a, b) => Number(b.id) - Number(a.id));
        renderBatches(batchRows);
        setMessage(batchesMessage, `${count(batchRows.length)} batch ditampilkan, diurutkan dari ID terbaru.`);
      } catch (error) {
        batchRows = []; renderBatches([]); setMessage(batchesMessage, error.message || 'Gagal memuat direktori batch.', true);
      }
    }

    function renderDetailGrid(root, fields, className) {
      root.replaceChildren();
      fields.forEach(([label, value]) => {
        const item = document.createElement('div'); item.className = className;
        const caption = document.createElement('span'); caption.textContent = label;
        const strong = document.createElement('strong'); strong.textContent = String(value ?? '—');
        item.append(caption, strong); root.append(item);
      });
    }

    async function showSupplierDetail(supplier) {
      setMessage(suppliersMessage, 'Memuat profil supplier...');
      try {
        const response = await api.apiRequest('suppliers.detail', { query: { id: supplier.id } });
        const item = response.data;
        $('#supplier-detail-title').textContent = codeValue(item.name);
        $('#supplier-detail-subtitle').textContent = `${codeValue(item.supplier_code)} · ${Number(item.is_active) === 1 ? 'Aktif' : 'Nonaktif'}`;
        renderDetailGrid(supplierDetailGrid, [
          ['Nama kontak', item.contact_person || '—'], ['Telepon supplier', item.phone || '—'], ['Email supplier', item.email || '—'],
          ['Alamat supplier', item.address || '—'], ['Total batch diterima', `${count(item.batch_count)} batch`],
          ['Total unit diterima', `${count(item.received_units)} unit`], ['Total unit tersisa', `${count(item.remaining_units)} unit`],
          ['Total nilai pembelian', money(item.purchase_value)], ['Catatan supplier', item.notes || '—'],
        ], 'supplier-detail-item');
        receiptsBody.replaceChildren();
        (item.recent_receipts || []).slice().sort((a, b) => Number(b.batch_id) - Number(a.batch_id)).forEach(receipt => {
          const row = document.createElement('tr');
          cell(row, `${codeValue(receipt.batch_code)} · ${codeLabel(receipt.product_code, receipt.product_name)}`);
          cell(row, `${count(receipt.quantity_received)} unit`, 'numeric');
          cell(row, money(receipt.unit_cost), 'numeric');
          cell(row, money(receipt.purchase_value), 'numeric');
          cell(row, `${count(receipt.quantity_remaining)} unit`, 'numeric');
          cell(row, receipt.received_at || '—');
          receiptsBody.append(row);
        });
        receiptsEmpty.hidden = (item.recent_receipts || []).length > 0;
        supplierDetailDialog.showModal(); setMessage(suppliersMessage, 'Profil supplier berhasil dimuat.');
      } catch (error) { setMessage(suppliersMessage, error.message || 'Gagal memuat profil supplier.', true); }
    }

    async function showBatchDetail(batch) {
      setMessage(batchesMessage, 'Memuat detail batch...');
      try {
        const response = await api.apiRequest('inventory.batch_detail', { query: { id: batch.id } });
        const item = response.data;
        $('#batch-detail-title').textContent = codeValue(item.batch_code);
        $('#batch-detail-subtitle').textContent = `${codeLabel(item.product_code, item.product_name)} · Batch ID ${codeValue(item.id)}`;
        const [statusText] = statusLabel(item.status);
        renderDetailGrid(batchDetailGrid, [
          ['Produk', codeLabel(item.product_code, item.product_name)],
          ['Supplier asal', item.supplier_id == null ? 'Tidak tercatat (batch historis)' : codeLabel(item.supplier_code, item.supplier_name)],
          ['Tanggal diterima', item.received_at], ['Tanggal kedaluwarsa', item.expires_on || 'Tanpa expired'],
          ['Status batch', statusText], ['Total unit diterima', `${count(item.quantity_received)} unit`],
          ['Total nilai pembelian', money(item.purchase_value)], ['Modal per unit', money(item.unit_cost)],
          ['Unit terjual', `${count(item.sold_quantity)} unit`], ['Unit OUT manual', `${count(item.out_quantity)} unit`],
          ['Unit expired', `${count(item.expired_quantity)} unit`], ['Koreksi turun', `${count(item.adjustment_down_quantity)} unit`],
          ['Unit tersisa', `${count(item.quantity_remaining)} unit`], ['Nilai modal tersisa', money(item.remaining_value)],
          ['Petugas penerima', item.username || '—'], ['Catatan batch', item.notes || '—'],
        ], 'batch-detail-item');
        batchMovementsBody.replaceChildren();
        (item.movements || []).slice().sort((a,b) => String(b.created_at || '').localeCompare(String(a.created_at || '')) || Number(b.movement_id || 0) - Number(a.movement_id || 0)).forEach(movement => {
          const row = document.createElement('tr');
          cell(row, movement.created_at || '—'); cell(row, movement.movement_type || '—');
          cell(row, `${count(movement.quantity)} unit`, 'numeric');
          cell(row, money(movement.cost_total), 'numeric');
          cell(row, movement.username || '—');
          cell(row, [movement.invoice_number || '', movement.notes || ''].filter(Boolean).join(' · ') || '—');
          batchMovementsBody.append(row);
        });
        batchMovementsEmpty.hidden = (item.movements || []).length > 0;
        batchDetailDialog.showModal(); setMessage(batchesMessage, 'Detail batch berhasil dimuat.');
      } catch (error) { setMessage(batchesMessage, error.message || 'Gagal memuat detail batch.', true); }
    }

    function openSupplierForm(supplier) {
      supplierForm.reset(); supplierFormMessage.textContent = '';
      supplierForm.elements.id.value = supplier?.id ?? '';
      supplierForm.elements.supplier_code.value = supplier ? codeValue(supplier.supplier_code) : 'Dibuat otomatis saat disimpan';
      for (const key of ['name', 'contact_person', 'phone', 'email', 'address', 'notes']) supplierForm.elements[key].value = supplier?.[key] ?? '';
      $('#supplier-dialog-title').textContent = supplier ? 'Ubah Data Supplier' : 'Tambah Supplier';
      supplierSave.textContent = supplier ? 'Simpan Perubahan' : 'Simpan Supplier';
      supplierDialog.showModal(); supplierForm.elements.name.focus();
    }

    if (!api || typeof api.apiRequest !== 'function') {
      setMessage(suppliersMessage, 'API client tidak tersedia. Muat ulang halaman.', true); return;
    }
    const auth = await window.MINIPOS_AUTH_READY;
    if (!auth) return;

    document.querySelectorAll('[data-section-view]').forEach(tab => tab.addEventListener('click', () => switchView(tab.dataset.sectionView)));
    $('#batch-refresh').addEventListener('click', () => void loadBatches());
    $('#batch-filter-apply').addEventListener('click', () => void loadBatches());
    $('#batch-filter-reset').addEventListener('click', () => {
      batchSearch.value = ''; batchSupplier.value = 'all'; batchFrom.value = ''; batchTo.value = ''; batchStatus.value = 'all'; void loadBatches();
    });
    batchSearch.addEventListener('input', () => {
      window.clearTimeout(batchSearchTimer); batchSearchTimer = window.setTimeout(() => void loadBatches(), 250);
    });
    batchSupplier.addEventListener('change', () => void loadBatches());
    batchStatus.addEventListener('change', () => void loadBatches());
    [batchFrom, batchTo].forEach(input => input.addEventListener('change', () => void loadBatches()));
    batchesBody.addEventListener('click', event => {
      const action = event.target.closest('button[data-action="batch-detail"]');
      if (!action) return;
      const row = action.closest('tr[data-batch-id]');
      const batch = row ? batchById.get(row.dataset.batchId) : null;
      if (batch) void showBatchDetail(batch);
    });
    document.querySelectorAll('[data-close-batch]').forEach(node => node.addEventListener('click', () => batchDetailDialog.close()));

    $('#supplier-add').addEventListener('click', () => openSupplierForm(null));
    $('#supplier-cancel').addEventListener('click', () => supplierDialog.close());
    $('#supplier-refresh').addEventListener('click', loadSuppliers);
    $('#supplier-reset').addEventListener('click', () => { searchInput.value = ''; statusInput.value = 'active'; void loadSuppliers(); });
    searchInput.addEventListener('input', () => { window.clearTimeout(searchTimer); searchTimer = window.setTimeout(loadSuppliers, 250); });
    statusInput.addEventListener('change', loadSuppliers);
    document.querySelectorAll('[data-close-detail]').forEach(node => node.addEventListener('click', () => supplierDetailDialog.close()));

    suppliersBody.addEventListener('click', async event => {
      const actionButton = event.target.closest('button[data-action]');
      if (!actionButton) return;
      const row = actionButton.closest('tr[data-supplier-id]');
      const supplier = row ? supplierById.get(row.dataset.supplierId) : null;
      if (!supplier) return;
      switch (actionButton.dataset.action) {
        case 'detail': await showSupplierDetail(supplier); break;
        case 'edit': openSupplierForm(supplier); break;
        case 'deactivate':
        case 'activate': {
          const active = actionButton.dataset.action === 'activate' ? 1 : 0;
          const verb = active ? 'mengaktifkan' : 'menonaktifkan';
          if (!window.confirm(`Yakin ${verb} supplier "${supplier.name}"?`)) return;
          actionButton.disabled = true;
          try {
            await api.apiRequest('suppliers.status', { method: 'POST', body: { id: Number(supplier.id), is_active: active } });
            await Promise.all([loadSuppliers(), loadSupplierFilter()]);
            setMessage(suppliersMessage, `Supplier berhasil ${active ? 'diaktifkan' : 'dinonaktifkan'}.`);
          } catch (error) { setMessage(suppliersMessage, error.message || 'Status supplier gagal diubah.', true); actionButton.disabled = false; }
          break;
        }
      }
    });

    supplierForm.addEventListener('submit', async event => {
      event.preventDefault(); if (busy) return;
      const body = Object.fromEntries(['name','contact_person','phone','email','address','notes'].map(key => [key, supplierForm.elements[key].value.trim()]));
      if (!body.name) { setMessage(supplierFormMessage, 'Nama supplier wajib diisi.', true); return; }
      const id = supplierForm.elements.id.value.trim();
      const action = id ? 'suppliers.update' : 'suppliers.create';
      if (id) body.id = Number(id);
      busy = true; supplierSave.disabled = true; setMessage(supplierFormMessage, 'Menyimpan data supplier...');
      try {
        const response = await api.apiRequest(action, { method: 'POST', body });
        supplierDialog.close(); await Promise.all([loadSuppliers(), loadSupplierFilter()]);
        setMessage(suppliersMessage, response.message || 'Supplier berhasil disimpan.');
      } catch (error) { setMessage(supplierFormMessage, error.message || 'Gagal menyimpan supplier.', true); }
      finally { busy = false; supplierSave.disabled = false; }
    });

    switchView('suppliers');
    await Promise.all([loadSuppliers(), loadSupplierFilter()]);
    await loadBatches();
  });
})();
