/* MINI MART Products UI. Business validation and data changes remain in Bash. */
(() => {
  'use strict';

  document.addEventListener('DOMContentLoaded', () => {
    if (document.body.dataset.page !== 'products') return;

    const api = window.MINIPOS_API;
    const searchInput = document.querySelector('#product-search');
    const statusInput = document.querySelector('#product-status');
    const lowStockInput = document.querySelector('#product-low-stock');
    const tableBody = document.querySelector('#products-table-body');
    const emptyState = document.querySelector('#products-empty');
    const message = document.querySelector('#products-message');
    const dialog = document.querySelector('#product-dialog');
    const form = document.querySelector('#product-form');
    const formMessage = document.querySelector('#product-form-message');
    const saveButton = document.querySelector('#product-save');
    const title = document.querySelector('#product-dialog-title');
    const productsById = new Map();
    let searchTimer = null;
    let isSaving = false;

    if (!api || typeof api.apiRequest !== 'function') {
      message.textContent = 'API client belum tersedia. Muat ulang halaman atau hubungi administrator.';
      return;
    }

    const rupiah = value => window.MINIPOS_FORMAT.idr(value ?? 0);
    const codeValue = window.MINIPOS_FORMAT.codeValue;

    const setMessage = (target, text, isError = false) => {
      target.textContent = text;
      target.style.color = isError ? '#b42318' : '';
    };

    const addCell = (row, value, className = '') => {
      const cell = document.createElement('td');
      if (className) cell.className = className;
      cell.textContent = String(value);
      row.append(cell);
      return cell;
    };

    const makeActionButton = (label, action, className) => {
      const button = document.createElement('button');
      button.type = 'button';
      button.className = `button ${className}`;
      button.dataset.action = action;
      button.textContent = label;
      return button;
    };

    const renderProducts = products => {
      tableBody.replaceChildren();
      productsById.clear();
      products.forEach(product => {
        productsById.set(String(product.id), product);
        const row = document.createElement('tr');
        addCell(row, codeValue(product.id));
        addCell(row, codeValue(product.product_code));
        addCell(row, codeValue(product.name));
        addCell(row, rupiah(product.original_price ?? product.price), 'numeric');
        addCell(row, rupiah(product.final_price ?? product.price), 'numeric');
        const promoCell = addCell(row, Number(product.promo_percent || 0) > 0 ? `${product.promo_percent}%` : '—');
        if (Number(product.promo_percent || 0) > 0) promoCell.title = 'Harga akhir berlaku selama periode promo.';
        addCell(row, product.stock, 'numeric');
        addCell(row, product.min_stock, 'numeric');

        const statusCell = document.createElement('td');
        const statusBadge = document.createElement('span');
        const activeValue = product.is_active_flag ?? product.is_active;
        const isActive = statusInput.value === 'active' ? true
          : statusInput.value === 'inactive' ? false
          : activeValue === true || String(activeValue).trim().toLowerCase() === 'true' || String(activeValue).trim() === '1';
        const isLow = Number(product.stock) <= Number(product.min_stock);
        statusBadge.className = `products-status${isActive ? '' : ' inactive'}${isActive && isLow ? ' low' : ''}`;
        statusBadge.textContent = isActive ? 'Aktif (1)' : 'Soft-delete (0)';
        if (isActive && isLow) statusBadge.title = 'Barang aktif; stok berada pada atau di bawah batas minimum.';
        statusCell.append(statusBadge);
        row.append(statusCell);

        const actionsCell = document.createElement('td');
        actionsCell.className = 'numeric';
        const actions = document.createElement('div');
        actions.className = 'products-actions';
        actions.append(makeActionButton('Ubah', 'edit', 'button-secondary'));
        if (isActive) actions.append(makeActionButton('Nonaktifkan', 'deactivate', 'button-quiet'));
        else actions.append(makeActionButton('Pulihkan', 'restore', 'button-primary'));
        actionsCell.append(actions);
        row.append(actionsCell);
        row.dataset.productId = String(product.id);
        tableBody.append(row);
      });
      emptyState.hidden = products.length !== 0;
    };

    const loadProducts = async () => {
      setMessage(message, 'Memuat daftar barang...');
      const query = {
        status: statusInput.value,
        search: searchInput.value.trim(),
        low_stock: lowStockInput.checked ? 1 : 0
      };
      try {
        // Haliq's shared api.js must support options.query and serialize it
        // alongside the action parameter (see docs/PRODUCTS.md handoff).
        const response = await api.apiRequest('products.list', { query });
        if (!Array.isArray(response.data)) throw new Error('Format data daftar barang tidak valid.');
        const ordered = response.data.slice().sort((a, b) => Number(b.id) - Number(a.id));
        renderProducts(ordered);
        setMessage(message, `${ordered.length} barang ditampilkan, ID terbaru di atas.`);
      } catch (error) {
        renderProducts([]);
        setMessage(message, error.message || 'Gagal memuat barang.', true);
      }
    };

    const openForm = product => {
      form.reset();
      formMessage.textContent = '';
      form.elements.id.value = product ? product.id : '';
      form.elements.product_code.value = product ? codeValue(product.product_code) : 'Dibuat otomatis saat disimpan';
      form.elements.name.value = product ? product.name : '';
      form.elements.price.value = product ? product.price : '';
      form.elements.min_stock.value = product ? product.min_stock : '0';
      title.textContent = product ? 'Ubah Data Barang' : 'Tambah Barang';
      saveButton.textContent = product ? 'Simpan Perubahan' : 'Simpan Barang';
      dialog.showModal();
      form.elements.name.focus();
    };

    const closeForm = () => {
      if (dialog.open) dialog.close();
    };

    document.querySelector('#product-add').addEventListener('click', () => openForm(null));
    document.querySelector('#product-cancel').addEventListener('click', closeForm);
    document.querySelector('#product-refresh').addEventListener('click', loadProducts);

    searchInput.addEventListener('input', () => {
      window.clearTimeout(searchTimer);
      searchTimer = window.setTimeout(loadProducts, 250);
    });
    statusInput.addEventListener('change', loadProducts);
    lowStockInput.addEventListener('change', loadProducts);

    tableBody.addEventListener('click', async event => {
      const button = event.target.closest('button[data-action]');
      if (!button) return;
      const row = button.closest('tr[data-product-id]');
      const product = row ? productsById.get(row.dataset.productId) : null;
      if (!product) return;

      if (button.dataset.action === 'edit') {
        openForm(product);
        return;
      }

      if (button.dataset.action === 'restore') {
        if (!window.confirm(`Pulihkan barang "${codeValue(product.name)}" (${codeValue(product.product_code)})? Barang akan kembali aktif.`)) return;
        button.disabled = true;
        try {
          await api.apiRequest('products.restore', { method: 'POST', body: { id: Number(product.id) } });
          await loadProducts();
          setMessage(message, `Barang ${codeValue(product.product_code)} berhasil dipulihkan.`);
        } catch (error) {
          setMessage(message, error.message || 'Gagal memulihkan barang.', true);
          button.disabled = false;
        }
        return;
      }

      if (button.dataset.action === 'deactivate') {
        const confirmed = window.confirm(`Nonaktifkan barang "${codeValue(product.name)}" (${codeValue(product.product_code)})?\n\nData barang dan riwayat transaksi tetap disimpan.`);
        if (!confirmed) return;
        button.disabled = true;
        try {
          await api.apiRequest('products.delete', { method: 'POST', body: { id: Number(product.id) } });
          await loadProducts();
          setMessage(message, `Barang ${codeValue(product.product_code)} berhasil dinonaktifkan.`);
        } catch (error) {
          setMessage(message, error.message || 'Gagal menonaktifkan barang.', true);
          button.disabled = false;
        }
      }
    });

    form.addEventListener('submit', async event => {
      event.preventDefault();
      if (isSaving) return;

      const idValue = form.elements.id.value.trim();
      const name = form.elements.name.value;
      const price = Number(form.elements.price.value);
      const minStock = Number(form.elements.min_stock.value);
      if (!Number.isSafeInteger(price) || price < 1) {
        setMessage(formMessage, 'Harga harus berupa bilangan Rupiah bulat dan lebih besar dari nol.', true);
        return;
      }
      if (!Number.isSafeInteger(minStock) || minStock < 0 || minStock > 4294967295) {
        setMessage(formMessage, 'Stok minimum harus berupa integer 0 sampai 4294967295.', true);
        return;
      }
      if (!name.trim()) {
        setMessage(formMessage, 'Nama barang wajib diisi.', true);
        return;
      }

      const body = { name, price, min_stock: minStock };
      const action = idValue ? 'products.update' : 'products.create';
      if (idValue) body.id = Number(idValue);

      isSaving = true;
      saveButton.disabled = true;
      setMessage(formMessage, 'Menyimpan data barang...');
      try {
        const response = await api.apiRequest(action, { method: 'POST', body });
        closeForm();
        await loadProducts();
        setMessage(message, response.message || 'Data barang berhasil disimpan.');
      } catch (error) {
        setMessage(formMessage, error.message || 'Gagal menyimpan data barang.', true);
      } finally {
        isSaving = false;
        saveButton.disabled = false;
      }
    });

    loadProducts();
  });
})();
