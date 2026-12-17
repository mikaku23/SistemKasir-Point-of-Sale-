/* MINI POS v5.0 Supplier UI. CRUD and validation stay in Bash business modules. */
(() => {
  'use strict';

  document.addEventListener('DOMContentLoaded', async () => {
    if (document.body?.dataset.page !== 'suppliers') return;
    const api = window.MINIPOS_API;
    const tableBody = document.querySelector('#suppliers-table-body');
    const emptyState = document.querySelector('#suppliers-empty');
    const message = document.querySelector('#suppliers-message');
    const searchInput = document.querySelector('#supplier-search');
    const statusInput = document.querySelector('#supplier-status-filter');
    const dialog = document.querySelector('#supplier-dialog');
    const form = document.querySelector('#supplier-form');
    const formMessage = document.querySelector('#supplier-form-message');
    const saveButton = document.querySelector('#supplier-save');
    const detailDialog = document.querySelector('#supplier-detail-dialog');
    const detailGrid = document.querySelector('#supplier-detail-grid');
    const receiptsBody = document.querySelector('#supplier-receipts-body');
    const receiptsEmpty = document.querySelector('#supplier-receipts-empty');
    const suppliersById = new Map();
    let searchTimer = null;
    let busy = false;

    const setMessage = (node, text, error = false) => {
      node.textContent = text;
      node.style.color = error ? 'var(--danger)' : '';
    };
    const cell = (row, text, className = '') => {
      const td = document.createElement('td');
      if (className) td.className = className;
      td.textContent = String(text ?? '—');
      row.append(td);
      return td;
    };
    const rupiah = value => window.MINIPOS_FORMAT.idr(value ?? 0);
    const codeValue = window.MINIPOS_FORMAT.codeValue;
    const codeLabel = window.MINIPOS_FORMAT.codeLabel;
    const makeButton = (text, action, cls) => {
      const button = document.createElement('button');
      button.type = 'button'; button.className = `button ${cls}`;
      button.dataset.action = action; button.textContent = text;
      return button;
    };

    const render = rows => {
      tableBody.replaceChildren(); suppliersById.clear();
      const active = rows.filter(row => Number(row.is_active) === 1);
      document.querySelector('#supplier-active-count').textContent = new Intl.NumberFormat('id-ID').format(active.length);
      document.querySelector('#supplier-batch-count').textContent = new Intl.NumberFormat('id-ID').format(rows.reduce((n, row) => n + Number(row.batch_count || 0), 0));
      document.querySelector('#supplier-unit-count').textContent = new Intl.NumberFormat('id-ID').format(rows.reduce((n, row) => n + Number(row.received_units || 0), 0));
      rows.forEach(supplier => {
        suppliersById.set(String(supplier.id), supplier);
        const row = document.createElement('tr');
        row.dataset.supplierId = String(supplier.id);
        cell(row, codeValue(supplier.id));
        cell(row, codeValue(supplier.supplier_code));
        cell(row, codeValue(supplier.name));
        cell(row, supplier.contact_person || '—');
        cell(row, supplier.phone || '—');
        cell(row, supplier.batch_count || 0, 'numeric');
        cell(row, supplier.received_units || 0, 'numeric');
        const statusCell = document.createElement('td');
        const badge = document.createElement('span');
        badge.className = `supplier-status${Number(supplier.is_active) === 1 ? '' : ' inactive'}`;
        badge.textContent = Number(supplier.is_active) === 1 ? 'Aktif' : 'Nonaktif';
        statusCell.append(badge); row.append(statusCell);
        const actionCell = document.createElement('td'); actionCell.className = 'numeric';
        const actions = document.createElement('div'); actions.className = 'supplier-actions';
        actions.append(makeButton('Detail', 'detail', 'button-secondary'), makeButton('Ubah', 'edit', 'button-quiet'));
        actions.append(Number(supplier.is_active) === 1
          ? makeButton('Nonaktifkan', 'deactivate', 'button-danger')
          : makeButton('Aktifkan', 'activate', 'button-primary'));
        actionCell.append(actions); row.append(actionCell); tableBody.append(row);
      });
      emptyState.hidden = rows.length > 0;
    };

    const load = async () => {
      setMessage(message, 'Memuat daftar supplier...');
      try {
        const response = await api.apiRequest('suppliers.list', { query: { status: statusInput.value, search: searchInput.value.trim() } });
        if (!Array.isArray(response.data)) throw new Error('Format daftar supplier tidak valid.');
        render(response.data);
        setMessage(message, `${response.data.length} supplier ditampilkan.`);
      } catch (error) {
        render([]); setMessage(message, error.message || 'Gagal memuat supplier.', true);
      }
    };

    const openForm = supplier => {
      form.reset(); formMessage.textContent = '';
      form.elements.id.value = supplier?.id ?? '';
      form.elements.supplier_code.value = supplier ? codeValue(supplier.supplier_code) : 'Dibuat otomatis saat disimpan';
      for (const key of ['name', 'contact_person', 'phone', 'email', 'address', 'notes']) {
        form.elements[key].value = supplier?.[key] ?? '';
      }
      document.querySelector('#supplier-dialog-title').textContent = supplier ? 'Ubah Data Supplier' : 'Tambah Supplier';
      saveButton.textContent = supplier ? 'Simpan Perubahan' : 'Simpan Supplier';
      dialog.showModal(); form.elements.name.focus();
    };

    const detail = async supplier => {
      setMessage(message, 'Memuat detail supplier...');
      try {
        const response = await api.apiRequest('suppliers.detail', { query: { id: supplier.id } });
        const item = response.data;
        document.querySelector('#supplier-detail-title').textContent = codeValue(item.name);
        document.querySelector('#supplier-detail-subtitle').textContent = `${codeValue(item.supplier_code)} · ${Number(item.is_active) === 1 ? 'Aktif' : 'Nonaktif'}`;
        detailGrid.replaceChildren();
        const fields = [
          ['Kontak', item.contact_person || '—'], ['Telepon', item.phone || '—'], ['Email', item.email || '—'],
          ['Alamat', item.address || '—'], ['Jumlah batch', item.batch_count || 0], ['Unit diterima', item.received_units || 0],
          ['Unit tersisa', item.remaining_units || 0], ['Nilai pembelian', rupiah(item.purchase_value)], ['Catatan', item.notes || '—'],
        ];
        fields.forEach(([label, value]) => {
          const box = document.createElement('div'); box.className = 'supplier-detail-item';
          const caption = document.createElement('span'); caption.textContent = label;
          const strong = document.createElement('strong'); strong.textContent = String(value);
          box.append(caption, strong); detailGrid.append(box);
        });
        receiptsBody.replaceChildren();
        (item.recent_receipts || []).forEach(receipt => {
          const row = document.createElement('tr');
          cell(row, `${codeValue(receipt.batch_code)} · ${codeLabel(receipt.product_code, receipt.product_name)}`);
          cell(row, receipt.quantity_received); cell(row, rupiah(receipt.unit_cost));
          cell(row, receipt.quantity_remaining); cell(row, receipt.received_at);
          receiptsBody.append(row);
        });
        receiptsEmpty.hidden = (item.recent_receipts || []).length > 0;
        detailDialog.showModal(); setMessage(message, 'Detail supplier berhasil dimuat.');
      } catch (error) { setMessage(message, error.message || 'Gagal memuat detail supplier.', true); }
    };

    if (!api || typeof api.apiRequest !== 'function') {
      setMessage(message, 'API client tidak tersedia. Muat ulang halaman.', true); return;
    }
    const auth = await window.MINIPOS_AUTH_READY;
    if (!auth) return;

    document.querySelector('#supplier-add').addEventListener('click', () => openForm(null));
    document.querySelector('#supplier-cancel').addEventListener('click', () => dialog.close());
    document.querySelector('#supplier-refresh').addEventListener('click', load);
    document.querySelector('#supplier-reset').addEventListener('click', () => { searchInput.value = ''; statusInput.value = 'active'; void load(); });
    searchInput.addEventListener('input', () => { window.clearTimeout(searchTimer); searchTimer = window.setTimeout(load, 250); });
    statusInput.addEventListener('change', load);
    document.querySelectorAll('[data-close-detail]').forEach(button => button.addEventListener('click', () => detailDialog.close()));

    tableBody.addEventListener('click', async event => {
      const button = event.target.closest('button[data-action]');
      if (!button) return;
      const row = button.closest('tr[data-supplier-id]');
      const supplier = row ? suppliersById.get(row.dataset.supplierId) : null;
      if (!supplier) return;
      switch (button.dataset.action) {
        case 'detail': await detail(supplier); break;
        case 'edit': openForm(supplier); break;
        case 'deactivate':
        case 'activate': {
          const active = button.dataset.action === 'activate' ? 1 : 0;
          const verb = active ? 'mengaktifkan' : 'menonaktifkan';
          if (!window.confirm(`Yakin ${verb} supplier "${supplier.name}"? ${active ? 'Supplier akan dapat dipilih pada stok masuk.' : 'Supplier tidak dapat dipakai untuk penerimaan baru; riwayat lama tetap tersimpan.'}`)) return;
          button.disabled = true;
          try {
            await api.apiRequest('suppliers.status', { method: 'POST', body: { id: Number(supplier.id), is_active: active } });
            await load(); setMessage(message, `Supplier berhasil ${active ? 'diaktifkan' : 'dinonaktifkan'}.`);
          } catch (error) { setMessage(message, error.message || 'Status supplier gagal diubah.', true); button.disabled = false; }
          break;
        }
        default: break;
      }
    });

    form.addEventListener('submit', async event => {
      event.preventDefault(); if (busy) return;
      const body = Object.fromEntries(['name','contact_person','phone','email','address','notes'].map(key => [key, form.elements[key].value.trim()]));
      if (!body.name) { setMessage(formMessage, 'Nama supplier wajib diisi.', true); return; }
      const id = form.elements.id.value.trim();
      const action = id ? 'suppliers.update' : 'suppliers.create';
      if (id) body.id = Number(id);
      busy = true; saveButton.disabled = true; setMessage(formMessage, 'Menyimpan data supplier...');
      try {
        const response = await api.apiRequest(action, { method: 'POST', body });
        dialog.close(); await load(); setMessage(message, response.message || 'Supplier berhasil disimpan.');
      } catch (error) { setMessage(formMessage, error.message || 'Gagal menyimpan supplier.', true); }
      finally { busy = false; saveButton.disabled = false; }
    });

    await load();
  });
})();
