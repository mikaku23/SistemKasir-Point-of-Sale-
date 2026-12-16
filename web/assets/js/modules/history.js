document.addEventListener('DOMContentLoaded', () => {
  if (document.body.dataset.page !== 'history') return;

  const form = document.querySelector('#history-filter');
  const invoiceInput = document.querySelector('#invoice-search');
  const dateFromInput = document.querySelector('#date-from');
  const dateToInput = document.querySelector('#date-to');
  const listElement = document.querySelector('#history-list');
  const messageElement = document.querySelector('#history-message');
  const detailPanel = document.querySelector('#history-detail-panel');
  const detailElement = document.querySelector('#history-detail');

  const money = value => new Intl.NumberFormat('id-ID', {
    style: 'currency',
    currency: 'IDR',
    maximumFractionDigits: 0
  }).format(Number(value || 0));

  const escapeHTML = value => String(value ?? '').replace(/[&<>"']/g, char => ({
    '&': '&amp;',
    '<': '&lt;',
    '>': '&gt;',
    '"': '&quot;',
    "'": '&#39;'
  })[char]);

  const formatDate = value => {
    if (!value) return '-';

    const date = new Date(value.replace(' ', 'T'));

    if (Number.isNaN(date.getTime())) return value;

    return new Intl.DateTimeFormat('id-ID', {
      dateStyle: 'medium',
      timeStyle: 'short'
    }).format(date);
  };

  async function request(action, params = {}) {
    const query = new URLSearchParams({
      action,
      ...params
    });

    const response = await fetch(`/cgi-bin/api.cgi?${query}`, {
      method: 'GET',
      credentials: 'same-origin',
      headers: {
        Accept: 'application/json'
      }
    });

    let result;

    try {
      result = await response.json();
    } catch {
      throw new Error('Respons server tidak valid.');
    }

    if (!response.ok || !result.ok) {
      if (response.status === 401) {
        location.href = '/login.html';
      }

      throw new Error(result.message || 'Permintaan gagal.');
    }

    return result.data;
  }

  function showMessage(message) {
    messageElement.textContent = message;
  }

  function renderList(transactions) {
    if (!Array.isArray(transactions)) {
      throw new Error('Format data riwayat tidak valid.');
    }

    if (transactions.length === 0) {
      listElement.innerHTML = `
        <tr>
          <td colspan="6">Tidak ada transaksi yang ditemukan.</td>
        </tr>
      `;
      return;
    }

    listElement.innerHTML = transactions.map((transaction, index) => `
      <tr>
        <td>${index + 1}</td>
        <td>${escapeHTML(transaction.invoice_number)}</td>
        <td>${money(transaction.total)}</td>
        <td>${money(transaction.paid)}</td>
        <td>${escapeHTML(formatDate(transaction.created_at))}</td>
        <td>
          <button
            class="button button-secondary"
            type="button"
            data-detail-id="${escapeHTML(transaction.id)}">
            Detail
          </button>
        </td>
      </tr>
    `).join('');
  }

  async function loadHistory() {
    showMessage('Memuat riwayat transaksi...');

    listElement.innerHTML = `
      <tr><td colspan="6">Memuat data...</td></tr>
    `;

    const params = {
      date_from: dateFromInput.value,
      date_to: dateToInput.value,
      invoice_search: invoiceInput.value.trim()
    };

    Object.keys(params).forEach(key => {
      if (!params[key]) delete params[key];
    });

    try {
      const data = await request('history.list', params);
      renderList(data);
      showMessage(`${data.length} transaksi ditemukan.`);
    } catch (error) {
      listElement.innerHTML = `
        <tr><td colspan="6">Gagal memuat data.</td></tr>
      `;
      showMessage(error.message);
    }
  }

  async function loadDetail(id) {
    detailPanel.hidden = false;
    detailElement.textContent = 'Memuat detail transaksi...';

    try {
      const data = await request('history.detail', { id });

      if (!data || !data.id) {
        throw new Error('Transaksi tidak ditemukan.');
      }

      const items = Array.isArray(data.details) ? data.details : [];

      detailElement.innerHTML = `
        <p><strong>Invoice:</strong> ${escapeHTML(data.invoice_number)}</p>
        <p><strong>Tanggal:</strong> ${escapeHTML(formatDate(data.created_at))}</p>
        <p><strong>Total:</strong> ${money(data.total)}</p>
        <p><strong>Dibayar:</strong> ${money(data.paid)}</p>
        <p><strong>Kembalian:</strong> ${money(data.change_amount)}</p>

        <h3>Daftar Barang</h3>

        <div style="overflow-x:auto">
          <table width="100%" cellpadding="10">
            <thead>
              <tr>
                <th>Kode</th>
                <th>Nama Barang</th>
                <th>Harga</th>
                <th>Jumlah</th>
                <th>Subtotal</th>
              </tr>
            </thead>
            <tbody>
              ${items.map(item => `
                <tr>
                  <td>${escapeHTML(item.product_code)}</td>
                  <td>${escapeHTML(item.product_name)}</td>
                  <td>${money(item.unit_price)}</td>
                  <td>${escapeHTML(item.quantity)}</td>
                  <td>${money(item.subtotal)}</td>
                </tr>
              `).join('')}
            </tbody>
          </table>
        </div>
      `;

      detailPanel.scrollIntoView({ behavior: 'smooth' });
    } catch (error) {
      detailElement.textContent = error.message;
    }
  }

  form.addEventListener('submit', event => {
    event.preventDefault();

    if (
      dateFromInput.value &&
      dateToInput.value &&
      dateFromInput.value > dateToInput.value
    ) {
      showMessage('Tanggal awal tidak boleh melebihi tanggal akhir.');
      return;
    }

    loadHistory();
  });

  document.querySelector('#history-reset').addEventListener('click', () => {
    form.reset();
    loadHistory();
  });

  listElement.addEventListener('click', event => {
    const button = event.target.closest('[data-detail-id]');

    if (!button) return;

    loadDetail(button.dataset.detailId);
  });

  document.querySelector('#history-close-detail').addEventListener('click', () => {
    detailPanel.hidden = true;
    detailElement.innerHTML = '';
  });

  loadHistory();
});
