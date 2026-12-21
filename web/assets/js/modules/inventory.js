/* MINI MART Inventory UI. Stock validation/costing remains in Bash + MySQL. */
(() => {
  'use strict';

  document.addEventListener('DOMContentLoaded', async () => {
    if (document.body?.dataset.page !== 'inventory') return;

    const api = window.MINIPOS_API;
    const searchInput = document.querySelector('#inventory-search');
    const lowStockInput = document.querySelector('#inventory-low-stock');
    const tableBody = document.querySelector('#inventory-table-body');
    const emptyState = document.querySelector('#inventory-empty');
    const message = document.querySelector('#inventory-message');
    const dialog = document.querySelector('#inventory-dialog');
    const form = document.querySelector('#inventory-form');
    const formMessage = document.querySelector('#inventory-form-message');
    const saveButton = document.querySelector('#inventory-save');
    const title = document.querySelector('#inventory-dialog-title');
    const selectedProduct = document.querySelector('#inventory-selected-product');
    const productContext = document.querySelector('#inventory-product-context');
    const salePricePanel = document.querySelector('#inventory-sale-price-panel');
    const saleOriginal = document.querySelector('#inventory-sale-original');
    const salePromo = document.querySelector('#inventory-sale-promo');
    const saleFinal = document.querySelector('#inventory-sale-final');
    const currentCostPanel = document.querySelector('#inventory-current-cost-panel');
    const currentCostDisplay = document.querySelector('#inventory-current-cost');
    const currentCostLabel = document.querySelector('#inventory-current-cost-label');
    const quantityField = document.querySelector('#inventory-quantity-field');
    const costField = document.querySelector('#inventory-cost-field');
    const costHint = document.querySelector('#inventory-cost-hint');
    const targetField = document.querySelector('#inventory-target-field');
    const expiryField = document.querySelector('#inventory-expiry-field');
    const openingCostField = document.querySelector('#inventory-opening-cost-field');
    const supplierField = document.querySelector('#inventory-supplier-field');
    const supplierInput = document.querySelector('#inventory-supplier-id');
    const quantityInput = document.querySelector('#inventory-quantity');
    const costInput = document.querySelector('#inventory-unit-cost');
    const targetInput = document.querySelector('#inventory-new-stock');
    const expiryInput = document.querySelector('#inventory-expiry-days');
    const openingCostInput = document.querySelector('#inventory-opening-unit-cost');
    const notesInput = document.querySelector('#inventory-notes');
    const helpText = document.querySelector('#inventory-form-help');
    const productsById = new Map();
    const historyBody = document.querySelector('#inventory-history-body');
    const historyEmpty = document.querySelector('#inventory-history-empty');
    const historyMessage = document.querySelector('#inventory-history-message');
    const historyTypeInput = document.querySelector('#inventory-history-type');
    const state = { products: [], requestVersion: 0, searchTimer: null, busy: false, mode: 'add' };

    const setMessage = (target, text, isError = false) => {
      target.textContent = text;
      target.style.color = isError ? '#b42318' : '';
    };

    const integerValue = value => {
      const text = String(value ?? '');
      if (!/^\d+$/.test(text)) return null;
      try { return BigInt(text); } catch { return null; }
    };

    // Keep BIGINT/DECIMAL text exact and use the same Indonesian Rupiah
    // presentation as the other screens; calculations remain server-side.
    const rupiah = value => value == null || value === ''
      ? 'Belum valuasi' : window.MINIPOS_FORMAT.idr(value);

    const formatCount = value => new Intl.NumberFormat('id-ID').format(value);
    const codeValue = window.MINIPOS_FORMAT.codeValue;
    const codeLabel = window.MINIPOS_FORMAT.codeLabel;

    const addCell = (row, value, className = '') => {
      const cell = document.createElement('td');
      if (className) cell.className = className;
      cell.textContent = String(value ?? '—');
      row.append(cell);
      return cell;
    };

    const actionButton = (label, action, className, disabled = false) => {
      const button = document.createElement('button');
      button.type = 'button';
      button.className = `button ${className}`;
      button.dataset.action = action;
      button.textContent = label;
      button.disabled = disabled;
      if (disabled) button.title = 'Stok atau modal barang belum siap untuk operasi ini.';
      return button;
    };

    const renderMetrics = products => {
      const units = products.reduce((sum, product) => sum + BigInt(String(product.stock)), 0n);
      const lowCount = products.filter(product => BigInt(String(product.stock)) <= BigInt(String(product.min_stock))).length;
      const unvaluedCount = products.filter(product => product.average_cost === null && BigInt(String(product.stock)) > 0n).length;
      document.querySelector('#inventory-product-count').textContent = formatCount(products.length);
      document.querySelector('#inventory-total-units').textContent = formatCount(units);
      document.querySelector('#inventory-low-count').textContent = formatCount(lowCount);
      document.querySelector('#inventory-unvalued-count').textContent = formatCount(unvaluedCount);
    };

    const renderProducts = products => {
      tableBody.replaceChildren();
      productsById.clear();
      renderMetrics(products);

      products.forEach(product => {
        productsById.set(String(product.id), product);
        const row = document.createElement('tr');
        addCell(row, codeValue(product.id));
        addCell(row, codeValue(product.product_code));
        addCell(row, codeValue(product.name));
        addCell(row, product.stock, 'numeric');
        addCell(row, product.min_stock, 'numeric');
        addCell(row, product.average_cost === null && BigInt(String(product.stock)) === 0n ? '—' : rupiah(product.average_cost), 'numeric');
        addCell(row, product.stock_value === null ? '—' : rupiah(product.stock_value), 'numeric');
        addCell(row, product.next_expiry || '—');
        addCell(row, product.days_to_expiry === null || product.days_to_expiry === undefined ? '—' : product.days_to_expiry, 'numeric');

        const statusCell = document.createElement('td');
        const status = document.createElement('span');
        status.className = 'inventory-status';
        if (product.average_cost === null && BigInt(String(product.stock)) > 0n) {
          status.classList.add('unvalued');
          status.textContent = 'Belum valuasi';
        } else if (BigInt(String(product.stock)) <= BigInt(String(product.min_stock))) {
          status.classList.add('low');
          status.textContent = 'Stok menipis';
        } else {
          status.textContent = 'Normal';
        }
        statusCell.append(status);
        row.append(statusCell);

        const actionCell = document.createElement('td');
        actionCell.className = 'numeric';
        const actions = document.createElement('div');
        actions.className = 'inventory-actions';
        actions.append(
          actionButton('IN', 'add', 'button-primary'),
          actionButton('OUT', 'issue', 'button-secondary', product.average_cost === null || Number(product.stock) < 1),
          actionButton('Koreksi', 'adjust', 'button-quiet'),
          ...(Number(product.stock) > 0 && product.average_cost === null ? [actionButton('Valuasi', 'opening', 'button-quiet')] : []),
        );
        actionCell.append(actions);
        row.append(actionCell);
        tableBody.append(row);
      });
      emptyState.hidden = products.length !== 0;
    };

    const loadInventory = async () => {
      const version = ++state.requestVersion;
      setMessage(message, 'Memuat data persediaan...');
      try {
        const query = {
          search: searchInput.value.trim(),
          low_stock: lowStockInput.checked ? 1 : 0,
        };
        const [inventoryResponse, productsResponse] = await Promise.all([
          api.apiRequest('inventory.list', { query }),
          api.apiRequest('products.list', { query: { status: 'active', ...query } }),
        ]);
        if (version !== state.requestVersion) return;
        if (!Array.isArray(inventoryResponse.data) || !Array.isArray(productsResponse.data)) {
          throw new Error('Format daftar stok atau harga produk dari server tidak valid.');
        }
        const productsByIdFromApi = new Map(productsResponse.data.map(item => [String(item.id), item]));
        state.products = inventoryResponse.data.map(item => {
          const product = productsByIdFromApi.get(String(item.id)) || {};
          return {
            ...item,
            price: product.price ?? item.price ?? null,
            original_price: product.original_price ?? product.price ?? item.price ?? null,
            final_price: product.final_price ?? product.price ?? item.price ?? null,
            promo_percent: product.promo_percent ?? 0,
          };
        }).sort((a, b) => Number(b.id) - Number(a.id));
        renderProducts(state.products);
        setMessage(message, `${formatCount(state.products.length)} produk aktif ditampilkan, diurutkan dari ID terbaru.`);
      } catch (error) {
        if (version !== state.requestVersion) return;
        renderProducts([]);
        setMessage(message, error.message || 'Gagal memuat stok barang.', true);
      }
    };


    const renderHistory = movements => {
      historyBody.replaceChildren();
      movements.forEach(movement => {
        const row = document.createElement('tr');
        addCell(row, movement.created_at || '—');
        addCell(row, movement.movement_type);
        addCell(row, codeLabel(movement.product_code, movement.product_name));
        addCell(row, movement.quantity, 'numeric');
        addCell(row, `${movement.stock_before} → ${movement.stock_after}`);
        addCell(row, rupiah(movement.unit_cost_snapshot), 'numeric');
        addCell(row, movement.cost_total === null ? '—' : rupiah(movement.cost_total), 'numeric');
        addCell(row, codeLabel(movement.supplier_code, movement.supplier_name || 'Supplier tidak tercatat'));
        addCell(row, movement.username || '—');
        addCell(row, movement.invoice_number ? codeValue(movement.invoice_number) : (movement.transaction_id ? `ID ${codeValue(movement.transaction_id)}` : '0'));
        historyBody.append(row);
      });
      historyEmpty.hidden = movements.length !== 0;
    };

    const loadHistory = async () => {
      setMessage(historyMessage, 'Memuat riwayat pergerakan stok...');
      try {
        const response = await api.apiRequest('inventory.history', {
          query: { movement_type: historyTypeInput.value, limit: 50 },
        });
        if (!Array.isArray(response.data)) throw new Error('Format riwayat pergerakan stok tidak valid.');
        const ordered = response.data.slice().sort((a, b) => String(b.created_at || '').localeCompare(String(a.created_at || '')) || Number(b.id || 0) - Number(a.id || 0));
        renderHistory(ordered);
        setMessage(historyMessage, `${formatCount(ordered.length)} pergerakan terakhir ditampilkan.`);
      } catch (error) {
        renderHistory([]);
        setMessage(historyMessage, error.message || 'Gagal memuat riwayat pergerakan stok.', true);
      }
    };

    const loadActiveSuppliers = async () => {
      supplierInput.replaceChildren(new Option('Memuat supplier...', ''));
      supplierInput.disabled = true;
      try {
        const response = await api.apiRequest('suppliers.list', { query: { status: 'active' } });
        const suppliers = Array.isArray(response.data) ? response.data : [];
        supplierInput.replaceChildren(new Option('Pilih supplier pemasok', ''));
        suppliers.forEach(supplier => {
          const label = `${codeLabel(supplier.supplier_code, supplier.name)}${supplier.phone ? ` · ${supplier.phone}` : ''}`;
          supplierInput.add(new Option(label, String(supplier.id)));
        });
        supplierInput.disabled = suppliers.length === 0;
        return suppliers.length > 0;
      } catch (error) {
        supplierInput.replaceChildren(new Option('Gagal memuat supplier', ''));
        setMessage(message, error.message || 'Daftar supplier gagal dimuat.', true);
        return false;
      }
    };

    const updateAdjustmentFields = () => {
      if (state.mode !== 'adjust') return;
      const selected = productsById.get(String(form.elements.product_id.value));
      const current = Number(selected?.stock || 0);
      const target = Number(targetInput.value || current);
      const adding = Number.isFinite(target) && target > current;
      const reducing = Number.isFinite(target) && target < current;
      const currentAverage = selected?.average_cost != null && Number(selected.average_cost) > 0 ? selected.average_cost : null;
      const lastBatchCost = selected?.last_batch_unit_cost != null && Number(selected.last_batch_unit_cost) > 0 ? selected.last_batch_unit_cost : null;
      const referenceHpp = currentAverage ?? lastBatchCost;
      const hasHpp = referenceHpp != null;
      const hppText = hasHpp ? rupiah(referenceHpp) : 'Belum tersedia';
      const hppSource = currentAverage != null ? 'HPP rata/unit saat ini' : 'HPP batch terakhir';

      // Always show the current HPP in the adjustment form. It is editable only
      // when a higher target creates a new batch; reductions use original batch
      // costs allocated by the backend and must never rewrite historical HPP.
      costField.hidden = false;
      costInput.disabled = !adding;
      costInput.required = adding;
      expiryField.hidden = !adding;
      expiryInput.disabled = !adding;
      if (adding) {
        costHint.textContent = hasHpp
          ? `${hppSource}: ${hppText}. Nilai ini diisi otomatis dan dapat diubah untuk batch tambahan.`
          : 'HPP rata/unit belum tersedia. Masukkan modal per unit berdasarkan bukti perolehan untuk batch tambahan.';
        helpText.textContent = `Stok bertambah ${formatCount(target - current)} unit. Sistem membuat batch tambahan; batch lama tidak diubah.`;
      } else if (reducing) {
        costHint.textContent = `${hppSource}: ${hppText}. Koreksi turun memakai HPP historis dari batch yang dialokasikan; nilai ini hanya referensi.`;
        helpText.textContent = `Stok berkurang ${formatCount(current - target)} unit. Sistem memakai alokasi batch dan HPP historis; modal batch lama tidak diubah.`;
      } else {
        costHint.textContent = `${hppSource}: ${hppText}. Kolom ini hanya informasi karena target stok belum berubah.`;
        helpText.textContent = 'Target sama dengan stok saat ini berarti tidak ada perubahan dan tidak akan membuat adjustment.';
      }
    };

    const openDialog = (product, mode) => {
      state.mode = mode;
      form.reset();
      form.elements.product_id.value = String(product.id);
      selectedProduct.textContent = `${codeLabel(product.product_code, product.name)} · stok saat ini ${codeValue(product.stock)} unit`;
      const originalPrice = product.price ?? product.original_price;
      const finalPrice = product.final_price ?? originalPrice;
      const promoPercent = Number(product.promo_percent || 0);
      const saleText = originalPrice == null ? 'Harga jual belum tersedia' : `Harga jual ${rupiah(originalPrice)}; harga akhir setelah promo ${rupiah(finalPrice)}.`;
      const currentAverageCost = product.average_cost != null && Number(product.average_cost) > 0 ? product.average_cost : null;
      const lastBatchUnitCost = product.last_batch_unit_cost != null && Number(product.last_batch_unit_cost) > 0 ? product.last_batch_unit_cost : null;
      const currentHppReference = currentAverageCost ?? lastBatchUnitCost;
      const currentHppText = currentHppReference == null ? 'Belum tervaluasi' : `${rupiah(currentHppReference)} / unit`;
      currentCostLabel.textContent = currentAverageCost != null ? 'HPP rata/unit saat ini' : lastBatchUnitCost != null ? 'HPP batch terakhir (referensi historis)' : 'HPP rata/unit saat ini';
      salePricePanel.hidden = mode !== 'add';
      currentCostPanel.hidden = mode !== 'adjust';
      saleOriginal.textContent = originalPrice == null ? 'Belum diatur' : rupiah(originalPrice);
      salePromo.textContent = `${promoPercent.toLocaleString('id-ID', { maximumFractionDigits: 2 })}%`;
      saleFinal.textContent = finalPrice == null ? 'Belum tersedia' : rupiah(finalPrice);
      currentCostDisplay.textContent = currentHppText;
      productContext.textContent = mode === 'add' ? `${saleText} Modal yang dimasukkan menjadi harga perolehan batch baru; harga jual produk tidak berubah.` : `Target stok dibandingkan dengan stok saat ini. ${saleText} Modal batch lama tetap memakai HPP historis.`;
      setMessage(formMessage, '');
      quantityField.hidden = mode === 'adjust';
      costField.hidden = !(mode === 'add' || mode === 'adjust');
      targetField.hidden = mode !== 'adjust';
      expiryField.hidden = !(mode === 'add' || mode === 'adjust' || mode === 'opening');
      openingCostField.hidden = mode !== 'opening';
      supplierField.hidden = mode !== 'add';
      supplierInput.disabled = mode !== 'add';
      supplierInput.required = mode === 'add';
      quantityInput.required = mode !== 'adjust' && mode !== 'opening';
      costInput.required = mode === 'add';
      targetInput.required = mode === 'adjust';
      notesInput.required = mode !== 'add';
      quantityInput.disabled = mode === 'adjust' || mode === 'opening';
      costInput.disabled = !(mode === 'add' || mode === 'adjust');
      targetInput.disabled = mode !== 'adjust';
      expiryInput.disabled = !(mode === 'add' || mode === 'adjust' || mode === 'opening');
      openingCostInput.disabled = mode !== 'opening';
      expiryInput.value = '365';
      targetInput.value = String(product.stock);
      const currentAverage = product.average_cost != null && Number(product.average_cost) > 0 ? product.average_cost : null;
      const lastBatchCost = product.last_batch_unit_cost != null && Number(product.last_batch_unit_cost) > 0 ? product.last_batch_unit_cost : null;
      const suggestedHpp = currentAverage ?? lastBatchCost;
      const suggestedCost = suggestedHpp == null ? '' : String(Math.round(Number(suggestedHpp)));
      const hasPreviousHpp = suggestedCost !== '';
      const hppSource = currentAverage != null ? 'HPP rata/unit saat ini' : 'HPP batch terakhir';
      costInput.value = (mode === 'add' || mode === 'adjust') ? suggestedCost : '';
      costHint.textContent = '';
      const costLabel = document.querySelector('#inventory-cost-label');

      if (mode === 'add') {
        if (costLabel) costLabel.textContent = 'Harga modal per unit (Rupiah)';
        costInput.disabled = false;
        costInput.required = true;
        costHint.textContent = hasPreviousHpp
          ? `${hppSource}: ${rupiah(suggestedHpp)}. Nilai ini diisi otomatis dan dapat diubah sesuai bukti pembelian.`
          : `Harga penjualan/asli: ${originalPrice == null ? 'Belum diatur' : rupiah(originalPrice)}. Ini hanya referensi harga jual, bukan harga modal pembelian.`;
        title.textContent = 'Stok Masuk (IN)';
        helpText.textContent = 'Pilih supplier dari data pemasok, lalu masukkan jumlah, modal beli per unit, dan masa berlaku. Harga jual/akhir produk di atas hanya informasi dan tidak otomatis menjadi harga modal.';
        document.querySelector('#inventory-dialog-kicker').textContent = 'PURCHASE RECEIPT';
        saveButton.textContent = 'Catat Stok Masuk';
      } else if (mode === 'opening') {
        costHint.textContent = '';
        title.textContent = 'Valuasi Saldo Stok Lama';
        helpText.textContent = 'Untuk stok yang sudah ada sebelum batch tracking. Jumlah tidak ditambah; sistem hanya membuat batch pembuka dengan modal dan masa berlaku yang kamu catat.';
        document.querySelector('#inventory-dialog-kicker').textContent = 'OPENING STOCK VALUATION';
        saveButton.textContent = 'Simpan Valuasi';
      } else if (mode === 'issue') {
        costHint.textContent = '';
        title.textContent = 'Stok Keluar Manual (OUT)';
        helpText.textContent = 'Gunakan untuk barang rusak, hilang, atau pemakaian internal. Batch dengan tanggal kedaluwarsa terdekat dikeluarkan lebih dahulu (FEFO).';
        document.querySelector('#inventory-dialog-kicker').textContent = 'MANUAL STOCK ISSUE';
        saveButton.textContent = 'Catat Stok Keluar';
      } else {
        title.textContent = 'Penyesuaian Stok (ADJUSTMENT)';
        helpText.textContent = 'Nilai target otomatis diawali stok saat ini. Jika tidak diubah, tidak ada adjustment yang disimpan. Jika diturunkan, sistem memakai HPP historis; jika dinaikkan, sistem membuat batch tambahan dengan modal per unit yang dapat diedit.';
        document.querySelector('#inventory-dialog-kicker').textContent = 'PHYSICAL STOCK COUNT';
        saveButton.textContent = 'Simpan Penyesuaian';
        if (costLabel) costLabel.textContent = 'Harga modal per unit (Rupiah)';
        costInput.value = suggestedCost;
        costHint.textContent = hasPreviousHpp
          ? `${hppSource}: ${rupiah(suggestedHpp)}. Nilai ini menjadi isian awal dan hanya dipakai bila stok target bertambah.`
          : 'HPP rata/unit saat ini belum tersedia. Modal baru wajib diisi jika stok target ditambah.';
        updateAdjustmentFields();
      }
      dialog.showModal();
    };

    const requestPayload = () => {
      const productId = integerValue(form.elements.product_id.value);
      if (!productId || productId < 1n || productId > BigInt(Number.MAX_SAFE_INTEGER)) {
        return { error: 'ID barang tidak valid.' };
      }
      const notes = notesInput.value.trim();
      if (notes.length > 255) return { error: 'Catatan maksimal 255 karakter.' };

      if (state.mode === 'adjust') {
        const target = integerValue(targetInput.value);
        if (target === null || target > 4294967295n) return { error: 'Stok target harus integer 0 sampai 4294967295.' };
        const current = integerValue(productsById.get(String(productId))?.stock);
        if (current !== null && target === current) return { noop: true };
        if (!notes) return { error: 'Alasan penyesuaian wajib diisi.' };
        if (state.mode === 'adjust' && Number(target) > Number(productsById.get(String(productId))?.stock || 0)) {
          const unitCost = integerValue(costInput.value);
          if (unitCost === null || unitCost < 1n) return { error: 'Penambahan stok perlu modal per unit.' };
          const expiryDays = integerValue(expiryInput.value);
          if (expiryDays === null || expiryDays > 36500n) return { error: 'Masa berlaku harus 0 sampai 36500 hari.' };
          return { action: 'inventory.adjust', body: { product_id: Number(productId), new_stock: Number(target), unit_cost: Number(unitCost), expiry_days: Number(expiryDays), notes } };
        }
        return { action: 'inventory.adjust', body: { product_id: Number(productId), new_stock: Number(target), notes } };
      }

      if (state.mode === 'opening') {
        const unitCost = integerValue(openingCostInput.value);
        const expiryDays = integerValue(expiryInput.value);
        if (unitCost === null || unitCost < 1n) return { error: 'Modal per unit saldo lama harus lebih besar dari nol.' };
        if (expiryDays === null || expiryDays > 36500n) return { error: 'Masa berlaku harus 0 sampai 36500 hari.' };
        if (!notes) return { error: 'Catatan sumber modal wajib diisi.' };
        return { action: 'inventory.opening_valuation', body: { product_id: Number(productId), unit_cost: Number(unitCost), expiry_days: Number(expiryDays), notes } };
      }

      const quantity = integerValue(quantityInput.value);
      if (quantity === null || quantity < 1n || quantity > 4294967295n) {
        return { error: 'Jumlah harus integer positif sampai 4294967295.' };
      }
      if (state.mode === 'add') {
        const supplierId = integerValue(supplierInput.value);
        if (supplierId === null || supplierId < 1n || supplierId > BigInt(Number.MAX_SAFE_INTEGER)) return { error: 'Supplier wajib dipilih untuk stok masuk.' };
        const unitCost = integerValue(costInput.value);
        if (unitCost === null || unitCost < 1n || unitCost > BigInt(Number.MAX_SAFE_INTEGER)) {
          return { error: 'Harga modal per unit harus integer Rupiah positif.' };
        }
        return {
          action: 'inventory.add',
          body: { product_id: Number(productId), supplier_id: Number(supplierId), quantity: Number(quantity), unit_cost: Number(unitCost), expiry_days: Number(expiryInput.value || 365), notes },
        };
      }
      return { action: 'inventory.issue', body: { product_id: Number(productId), quantity: Number(quantity), notes } };
    };

    if (!api || typeof api.apiRequest !== 'function') {
      setMessage(message, 'API client belum tersedia. Muat ulang halaman atau hubungi administrator.', true);
      return;
    }

    try {
      const auth = await window.MINIPOS_AUTH_READY;
      if (!auth) return;
    } catch {
      return;
    }

    document.querySelector('#inventory-refresh').addEventListener('click', () => void loadInventory());
    document.querySelector('#inventory-history-refresh').addEventListener('click', () => void loadHistory());
    historyTypeInput.addEventListener('change', () => void loadHistory());
    document.querySelector('#inventory-clear').addEventListener('click', () => {
      searchInput.value = '';
      lowStockInput.checked = false;
      void loadInventory();
    });
    searchInput.addEventListener('input', () => {
      window.clearTimeout(state.searchTimer);
      state.searchTimer = window.setTimeout(() => void loadInventory(), 250);
    });
    lowStockInput.addEventListener('change', () => void loadInventory());

    tableBody.addEventListener('click', async event => {
      const button = event.target.closest('button[data-action]');
      if (!button || button.disabled) return;
      const row = button.closest('tr');
      const productId = row?.querySelector('td')?.textContent;
      const selected = productsById.get(String(productId));
      if (!selected) {
        setMessage(message, 'Data barang tidak ditemukan pada tampilan. Muat ulang daftar stok.', true);
        return;
      }
      if (button.dataset.action === 'add') {
        const hasSuppliers = await loadActiveSuppliers();
        if (!hasSuppliers) {
          setMessage(message, 'Belum ada supplier aktif. Tambahkan supplier melalui menu Supplier terlebih dahulu.', true);
          return;
        }
      }
      openDialog(selected, button.dataset.action);
    });

    document.querySelector('#inventory-cancel').addEventListener('click', () => dialog.close());
    targetInput.addEventListener('input', updateAdjustmentFields);
    dialog.addEventListener('click', event => {
      if (event.target === dialog) dialog.close();
    });

    form.addEventListener('submit', async event => {
      event.preventDefault();
      if (state.busy) return;
      const request = requestPayload();
      if (request.noop) {
        dialog.close();
        setMessage(message, 'Stok tidak berubah. Tidak ada adjustment yang dicatat.');
        return;
      }
      if (request.error) {
        setMessage(formMessage, request.error, true);
        return;
      }

      const product = productsById.get(form.elements.product_id.value);
      const operationLabel = state.mode === 'add' ? 'stok masuk' : state.mode === 'issue' ? 'stok keluar' : state.mode === 'opening' ? 'valuasi saldo awal' : 'penyesuaian stok';
      const amountLabel = state.mode === 'adjust' ? `target stok ${request.body.new_stock}` : state.mode === 'opening' ? 'saldo stok tanpa menambah jumlah' : `${request.body.quantity} unit`;
      if (!window.confirm(`Konfirmasi ${operationLabel} untuk ${codeLabel(product?.product_code, product?.name)} dengan ${amountLabel}?`)) return;

      state.busy = true;
      saveButton.disabled = true;
      setMessage(formMessage, 'Menyimpan pergerakan stok...');
      try {
        const response = await api.apiRequest(request.action, { method: 'POST', body: request.body });
        dialog.close();
        form.reset();
        setMessage(message, response.message || `${operationLabel} berhasil dicatat.`);
        await Promise.all([loadInventory(), loadHistory()]);
      } catch (error) {
        setMessage(formMessage, error.message || `Gagal menyimpan ${operationLabel}.`, true);
      } finally {
        state.busy = false;
        saveButton.disabled = false;
      }
    });

    await Promise.all([loadInventory(), loadHistory()]);
  });
})();
