(() => {
  'use strict';
  document.addEventListener('DOMContentLoaded', async () => {
    if (document.body.dataset.page !== 'history') return;
    const $ = selector => document.querySelector(selector);
    const formatMoney = value => window.MINIPOS_FORMAT.idr(value ?? 0);
    const codeValue = window.MINIPOS_FORMAT.codeValue;
    const codeLabel = window.MINIPOS_FORMAT.codeLabel;
    const today = new Date();
    const localDate = date => `${date.getFullYear()}-${String(date.getMonth()+1).padStart(2,'0')}-${String(date.getDate()).padStart(2,'0')}`;
    const firstDay = new Date(today.getFullYear(), today.getMonth(), 1);
    $('#history-from').value = localDate(firstDay);
    $('#history-to').value = localDate(today);
    const message = text => { $('#history-message').textContent = text; };
    const escapeHtml = value => String(value ?? '').replace(/[&<>"']/g, char => ({ '&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;' })[char]);
    let currentRows = [];

    async function loadRows(event) {
      event?.preventDefault();
      const from = $('#history-from').value, to = $('#history-to').value, search = $('#history-search').value.trim();
      if (!from || !to || from > to) { message('Rentang tanggal tidak valid.'); return; }
      message('Memuat riwayat transaksi...');
      $('#history-table-body').replaceChildren();
      $('#history-empty').hidden = true;
      try {
        const response = await window.MINIPOS_API.apiRequest('history.list', { query: { date_from: from, date_to: to, invoice_search: search, limit: 200 } });
        currentRows = (Array.isArray(response.data) ? response.data : []).slice()
          .sort((a, b) => Number(b.id) - Number(a.id));
        currentRows.forEach(row => {
          const tr = document.createElement('tr');
          tr.innerHTML = `<td><strong>${escapeHtml(codeValue(row.invoice_number))}</strong><small class="cell-subtitle">#${escapeHtml(codeValue(row.id))}</small></td><td>${escapeHtml(row.created_at)}</td><td class="numeric">${Number(row.quantity_total || 0)} unit</td><td class="numeric">${formatMoney(row.subtotal)}</td><td class="numeric">${formatMoney(row.discount_total)}</td><td class="numeric">${escapeHtml(row.tax_percent)}% · ${formatMoney(row.tax_amount)}</td><td class="numeric"><strong>${formatMoney(row.total)}</strong></td><td class="numeric"><button class="button button-small button-glass" type="button" data-detail-id="${escapeHtml(codeValue(row.id))}">Detail</button></td>`;
          $('#history-table-body').append(tr);
        });
        $('#history-empty').hidden = currentRows.length !== 0;
        message(`${currentRows.length} transaksi ditemukan (maksimal 200 baris, ID terbaru di atas).`);
      } catch (error) { message(error.message || 'Gagal memuat riwayat.'); }
    }

    async function showDetail(id) {
      const content = $('#history-detail-content');
      content.innerHTML = '<p class="muted">Memuat detail transaksi...</p>';
      $('#history-detail-dialog').showModal();
      try {
        const response = await window.MINIPOS_API.apiRequest('history.detail', { query: { id } });
        const data = response.data;
        const rows = (data.items || []).map(item => {
          const batches = (item.batch_allocations || []).map(batch => `${escapeHtml(codeValue(batch.batch_code))} · ${Number(batch.quantity)} unit · HPP/unit ${formatMoney(batch.unit_cost)} · HPP ${formatMoney(batch.cost_total)} · Expired ${escapeHtml(batch.expires_on || 'Tanpa expired')}`).join('<br>');
          const trace = batches ? `<small class="cell-subtitle">Alokasi FEFO:<br>${batches}</small>` : '<small class="cell-subtitle">Alokasi batch belum tersedia</small>';
          return `<tr><td><strong>${escapeHtml(codeValue(item.name))}</strong><small class="cell-subtitle">${escapeHtml(codeValue(item.product_code))} · Promo ${escapeHtml(item.promo_percent)}%</small>${trace}</td><td class="numeric">${Number(item.quantity)}</td><td class="numeric">${formatMoney(item.original_unit_price)}</td><td class="numeric">${formatMoney(item.unit_price)}</td><td class="numeric">${formatMoney(item.discount_subtotal)}</td><td class="numeric">${formatMoney(item.subtotal)}</td></tr>`;
        }).join('');
        content.innerHTML = `<div class="detail-summary"><div><span>Invoice</span><strong>${escapeHtml(codeValue(data.invoice_number))}</strong></div><div><span>Waktu</span><strong>${escapeHtml(data.created_at)}</strong></div></div><div class="table-wrap"><table class="data-table"><thead><tr><th>Barang</th><th class="numeric">Qty</th><th class="numeric">Harga asli</th><th class="numeric">Harga akhir</th><th class="numeric">Diskon</th><th class="numeric">Subtotal</th></tr></thead><tbody>${rows || '<tr><td colspan="6">Tidak ada rincian.</td></tr>'}</tbody></table></div><dl class="payment-breakdown"><div><dt>Subtotal setelah promo</dt><dd>${formatMoney(data.subtotal)}</dd></div><div><dt>Total potongan</dt><dd>${formatMoney(data.discount_total)}</dd></div><div><dt>PPN ${escapeHtml(data.tax_percent)}%</dt><dd>${formatMoney(data.tax_amount)}</dd></div><div><dt>Total bayar</dt><dd>${formatMoney(data.total)}</dd></div><div><dt>Uang diterima</dt><dd>${formatMoney(data.paid)}</dd></div><div><dt>Uang kembalian</dt><dd>${formatMoney(data.change_amount)}</dd></div><div><dt>HPP snapshot</dt><dd>${data.cost_total == null ? 'Belum lengkap' : formatMoney(data.cost_total)}</dd></div></dl>`;
      } catch (error) { content.textContent = error.message || 'Detail gagal dimuat.'; }
    }

    $('#history-filter').addEventListener('submit', loadRows);
    $('#history-refresh').addEventListener('click', loadRows);
    $('#history-table-body').addEventListener('click', event => {
      const button = event.target.closest('[data-detail-id]');
      if (button) showDetail(button.dataset.detailId);
    });
    document.querySelectorAll('[data-close-dialog]').forEach(button => button.addEventListener('click', () => $('#history-detail-dialog').close()));
    const auth = await window.MINIPOS_AUTH_READY;
    if (auth) await loadRows();
  });
})();
