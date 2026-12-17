document.addEventListener('DOMContentLoaded', async () => {
  if (document.body.dataset.page !== 'dashboard') return;

  const money = value => window.MINIPOS_FORMAT.idr(value ?? 0);
  const setMetric = (name, value, formatter = item => String(item ?? 0)) => {
    const target = document.querySelector(`[data-metric="${name}"]`);
    if (target) target.textContent = formatter(value);
  };

  try {
    const auth = await window.MINIPOS_AUTH_READY;
    if (!auth) return;
    const { data } = await window.MINIPOS_API.apiRequest('dashboard.summary');
    setMetric('active-products', data.active_products);
    setMetric('transactions-today', data.transactions_today);
    setMetric('sales-today', data.sales_today, money);
    setMetric('low-stock', data.low_stock_products);
    setMetric('cogs-today', data.cogs_today, value => value === null ? 'Belum lengkap' : money(value));
    setMetric('gross-profit-today', data.gross_profit_today, value => value === null ? 'Belum lengkap' : money(value));
    setMetric('expenses-today', data.operating_expenses_today, money);
    setMetric('inventory-losses-today', data.inventory_losses_today, value => value === null ? 'Belum lengkap' : money(value));
    setMetric('net-profit-today', data.net_operating_profit_today, value => value === null ? 'Belum lengkap' : money(value));

    const generatedAt = document.querySelector('[data-generated-at]');
    if (generatedAt) generatedAt.textContent = `Diperbarui: ${data.generated_at}`;
    const costingNote = document.querySelector('[data-costing-note]');
    if (costingNote && Number(data.costing_complete_today) !== 1) {
      costingNote.textContent = 'Sebagian transaksi atau pengurangan stok hari ini belum memiliki snapshot HPP. Laba tidak ditampilkan agar tidak menghasilkan angka yang menyesatkan.';
    } else if (costingNote) {
      costingNote.textContent = 'Angka laba hanya berdasarkan HPP dan beban yang tercatat. Pencatatan beban melalui UI belum tersedia; pajak, retur, diskon, serta biaya yang belum dicatat tidak termasuk.';
    }
  } catch (error) {
    const target = document.querySelector('[data-dashboard-error]');
    if (target) target.textContent = error.message;
  }
});
