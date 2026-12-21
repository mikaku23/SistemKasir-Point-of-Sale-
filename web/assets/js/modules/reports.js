(() => {
  'use strict';

  document.addEventListener('DOMContentLoaded', async () => {
    if (document.body.dataset.page !== 'reports') return;

    const $ = selector => document.querySelector(selector);
    const money = value => window.MINIPOS_FORMAT.idr(value ?? 0);
    const codeValue = window.MINIPOS_FORMAT.codeValue;
    const codeLabel = window.MINIPOS_FORMAT.codeLabel;
    const integer = value => new Intl.NumberFormat('id-ID', { maximumFractionDigits: 0 }).format(Number(value || 0));
    const percent = value => value == null ? 'Belum lengkap' : `${Number(value).toLocaleString('id-ID', { maximumFractionDigits: 2 })}%`;
    const dateText = date => `${date.getFullYear()}-${String(date.getMonth()+1).padStart(2,'0')}-${String(date.getDate()).padStart(2,'0')}`;
    const now = new Date();
    $('#reports-from').value = dateText(new Date(now.getFullYear(), now.getMonth(), 1));
    $('#reports-to').value = dateText(now);

    const escapeHtml = value => String(value ?? '').replace(/[&<>"']/g, char => ({ '&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;' })[char]);
    const showValue = value => value == null ? 'Belum lengkap' : money(value);
    const message = text => { $('#reports-message').textContent = text; };
    let latestReport = null;

    function setMoneyFields(data) {
      const moneyKeys = [
        'gross_sales','discount_total','revenue','tax_collected','payment_total','cash_tendered','change_returned',
        'cogs','gross_profit','manual_out_cost','expired_loss','adjustment_loss','inventory_losses',
        'operating_expenses','operating_result','current_inventory_value','capital_batch_received_period',
        'capital_batch_received_lifetime','stock_in_cost','batch_sales_revenue_total'
      ];
      moneyKeys.forEach(key => {
        document.querySelectorAll(`[data-report="${key}"]`).forEach(target => {
          target.textContent = showValue(data[key]);
        });
      });
      ['items_sold','current_inventory_units','stock_in_quantity','manual_out_quantity','expired_quantity','adjustment_down_quantity'].forEach(key => {
        document.querySelectorAll(`[data-report="${key}"]`).forEach(target => {
          target.textContent = integer(data[key]);
        });
      });
      document.querySelectorAll('[data-report="gross_margin_percent"]').forEach(target => {
        target.textContent = percent(data.gross_margin_percent);
      });
    }

    function drawChart(days) {
      const chart = $('#reports-chart');
      chart.replaceChildren();
      if (!days?.length) {
        const empty = document.createElement('p');
        empty.className = 'muted';
        empty.textContent = 'Belum ada penjualan pada periode ini.';
        chart.append(empty);
        return;
      }
      const peak = Math.max(1, ...days.map(day => Number(day.revenue || 0)));
      days.forEach(day => {
        const item = document.createElement('div'); item.className = 'chart-row';
        const label = document.createElement('span'); label.textContent = String(day.date).slice(5);
        const track = document.createElement('div'); track.className = 'chart-track';
        const bar = document.createElement('i');
        bar.style.width = `${Math.max(1, Number(day.revenue || 0) / peak * 100)}%`;
        track.append(bar);
        const value = document.createElement('strong'); value.textContent = money(day.revenue);
        item.append(label, track, value); chart.append(item);
      });
    }

    function setConclusion(data) {
      const title = $('#reports-conclusion-title');
      const text = $('#reports-conclusion-text');
      const status = $('#reports-conclusion-status');
      const card = $('#reports-conclusion-card');
      const result = data.operating_result;
      $('#reports-period-caption').textContent = `Periode ${data.date_from} sampai ${data.date_to} · ${integer(data.transaction_count)} transaksi · ${integer(data.items_sold)} unit terjual`;
      card.classList.remove('is-positive', 'is-negative', 'is-incomplete', 'is-neutral');

      const complete = data.costing_complete === true && data.batch_reconciliation_complete === true && data.gross_profit != null && result != null;
      if (!complete) {
        title.textContent = 'Laporan belum dapat disimpulkan sepenuhnya';
        status.textContent = 'Perlu pemeriksaan';
        status.className = 'report-status is-warning';
        card.classList.add('is-incomplete');
        text.textContent = 'Sebagian HPP atau alokasi batch belum lengkap / belum cocok. Angka penjualan tetap ditampilkan, tetapi laba bersih jangan dianggap final sebelum data batch direkonsiliasi.';
        return;
      }
      if (Number(result) > 0) {
        title.textContent = 'Periode mencatat laba operasional';
        status.textContent = 'Laba'; status.className = 'report-status is-positive';
        card.classList.add('is-positive');
      } else if (Number(result) < 0) {
        title.textContent = 'Periode mencatat rugi operasional';
        status.textContent = 'Rugi'; status.className = 'report-status is-negative';
        card.classList.add('is-negative');
      } else {
        title.textContent = 'Periode berada pada titik impas';
        status.textContent = 'Impas'; status.className = 'report-status is-neutral';
        card.classList.add('is-neutral');
      }

      const stockLoss = Number(data.inventory_losses || 0);
      const expenses = Number(data.operating_expenses || 0);
      const outLoss = Number(data.manual_out_cost || 0);
      const expiredLoss = Number(data.expired_loss || 0);
      const adjustmentLoss = Number(data.adjustment_loss || 0);
      const beforeStockLoss = data.operating_result_before_inventory_losses ?? (Number(data.gross_profit || 0) - expenses);
      text.textContent = `Penjualan bersih ${money(data.revenue)} dikurangi HPP barang yang benar-benar terjual ${money(data.cogs)} menghasilkan laba kotor ${money(data.gross_profit)}. Setelah beban operasional ${money(expenses)}, hasil sebelum beban stok non-penjualan adalah ${money(beforeStockLoss)}. Beban stok non-penjualan berjumlah ${money(stockLoss)} (OUT ${money(outLoss)}, expired ${money(expiredLoss)}, koreksi turun ${money(adjustmentLoss)}), sehingga laba/rugi bersih operasional tercatat ${money(result)}. PPN ${money(data.tax_collected)} dipisahkan karena dibayar pembeli dan bukan pendapatan toko.`;
    }

    function renderProducts(data) {
      const body = $('#reports-products-body'); body.replaceChildren();
      (data.top_products || []).forEach(item => {
        const row = document.createElement('tr');
        [item.product_name, `${integer(item.quantity)} unit`, money(item.revenue), showValue(item.cogs), showValue(item.gross_profit)].forEach((value, index) => {
          const cell = document.createElement('td'); cell.textContent = value;
          if (index > 0) cell.className = 'numeric';
          row.append(cell);
        });
        body.append(row);
      });
      $('#reports-products-empty').hidden = (data.top_products || []).length !== 0;
    }

    function renderBatches(data) {
      const body = $('#reports-batches-body'); body.replaceChildren();
      (data.batch_profitability || []).slice().sort((a, b) => Number(b.batch_id) - Number(a.batch_id)).forEach(batch => {
        const row = document.createElement('tr');
        const product = document.createElement('td');
        product.innerHTML = `<strong>${escapeHtml(codeValue(batch.batch_code))} · ${escapeHtml(codeValue(batch.product_name))}</strong><small class="cell-subtitle">${escapeHtml(codeValue(batch.product_code))} · Expired: ${escapeHtml(batch.expires_on || 'Tanpa expired')}</small>`;
        row.append(product);
        const supplier = document.createElement('td');
        supplier.textContent = batch.supplier_id == null
          ? codeLabel('0', 'Supplier tidak tercatat (batch historis)')
          : codeLabel(batch.supplier_code, batch.supplier_name);
        row.append(supplier);
        const soldQty = Number(batch.sold_quantity || 0);
        const averageFinal = batch.average_final_unit_price ?? (soldQty > 0 ? Number(batch.sales_revenue || 0) / soldQty : null);
        const nonSalesQty = Number(batch.manual_out_quantity || 0) + Number(batch.expired_quantity || 0) + Number(batch.adjustment_down_quantity || 0);
        [
          batch.received_at,
          `${integer(batch.quantity_received)} unit`,
          money(batch.unit_cost),
          money(batch.initial_batch_value),
          `${integer(soldQty)} unit`,
          averageFinal == null ? '—' : money(averageFinal),
          money(batch.sales_original),
          money(batch.promo_discount),
          money(batch.sales_revenue),
          money(batch.sales_cogs),
          money(batch.gross_profit),
          `${integer(nonSalesQty)} unit · ${money(Number(batch.manual_out_cost || 0) + Number(batch.expired_cost || 0) + Number(batch.adjustment_down_cost || 0))}`,
          `${integer(batch.remaining_quantity)} unit`,
          money(batch.remaining_value)
        ].forEach((value, index) => {
          const cell = document.createElement('td'); cell.textContent = value;
          if (index > 0) cell.className = 'numeric';
          row.append(cell);
        });
        body.append(row);
      });
      $('#reports-batches-empty').hidden = (data.batch_profitability || []).length !== 0;
      const reconciliation = $('#reports-batch-reconciliation');
      reconciliation.classList.toggle('is-success', Boolean(data.batch_reconciliation_complete));
      reconciliation.classList.toggle('is-warning', !data.batch_reconciliation_complete);
      reconciliation.textContent = data.batch_reconciliation_complete
        ? `REKONSILIASI COCOK — Penjualan bersih batch ${money(data.batch_sales_revenue_total)} = omzet bersih ${money(data.revenue)}; HPP batch ${money(data.batch_sales_cogs_total)} = HPP laporan ${money(data.cogs)}; laba kotor batch ${money(data.batch_gross_profit_total)} = laba kotor laporan ${money(data.gross_profit)}. Modal awal batch pada baris detail tidak dikurangkan seluruhnya; hanya HPP unit terjual yang masuk ke biaya penjualan.`
        : `REKONSILIASI BELUM LENGKAP — Penjualan bersih batch ${money(data.batch_sales_revenue_total)} dibanding omzet ${money(data.revenue)}; HPP batch ${money(data.batch_sales_cogs_total)} dibanding HPP laporan ${showValue(data.cogs)}. Periksa transaksi lama, saldo batch, atau alokasi FEFO.`;
    }

    function renderSupplierDetails(data) {
      const receiptsBody = $('#reports-supplier-receipts-body');
      receiptsBody.replaceChildren();
      (data.supplier_receipts || []).forEach(item => {
        const row = document.createElement('tr');
        const supplierName = item.supplier_id == null
          ? codeLabel('0', 'Supplier tidak tercatat (batch historis)')
          : codeLabel(item.supplier_code, item.supplier_name);
        const productName = `${codeValue(item.batch_code)} · ${codeLabel(item.product_code, item.product_name)}`;
        [item.received_at, supplierName, codeValue(item.batch_code), productName,
          `${integer(item.quantity_received)} unit`, money(item.unit_cost), money(item.purchase_value),
          item.expires_on || 'Tanpa expired', item.received_by || '—'].forEach((value, index) => {
          const cell = document.createElement('td');
          cell.textContent = String(value ?? '—');
          if (index >= 4 && index <= 6) cell.className = 'numeric';
          row.append(cell);
        });
        receiptsBody.append(row);
      });
      $('#reports-supplier-receipts-empty').hidden = (data.supplier_receipts || []).length !== 0;

      const salesBody = $('#reports-supplier-sales-body');
      salesBody.replaceChildren();
      (data.supplier_sales_trace || []).forEach(item => {
        const row = document.createElement('tr');
        const supplierName = item.supplier_id == null
          ? codeLabel('0', 'Supplier tidak tercatat (batch historis)')
          : codeLabel(item.supplier_code, item.supplier_name);
        const productName = `${codeLabel(item.product_code, item.product_name)} · ${codeValue(item.batch_code)}`;
        [codeValue(item.invoice_number), item.sold_at, supplierName, productName,
          `${integer(item.quantity)} unit`, money(item.sales_unit_price), money(item.allocated_revenue),
          money(item.unit_cost), money(item.allocated_cogs), money(item.allocated_gross_profit)].forEach((value, index) => {
          const cell = document.createElement('td');
          cell.textContent = String(value ?? '—');
          if (index >= 4) cell.className = 'numeric';
          row.append(cell);
        });
        salesBody.append(row);
      });
      $('#reports-supplier-sales-empty').hidden = (data.supplier_sales_trace || []).length !== 0;
    }

    function renderBreakdowns(data) {
      const taxBody = $('#reports-tax-body'); taxBody.replaceChildren();
      (data.tax_breakdown || []).forEach(item => {
        const row = document.createElement('tr');
        [`${percent(item.tax_percent)}`, integer(item.transaction_count), money(item.tax_base), money(item.tax_amount), money(item.payment_total)].forEach((value, index) => {
          const cell = document.createElement('td'); cell.textContent = value;
          if (index > 0) cell.className = 'numeric';
          row.append(cell);
        });
        taxBody.append(row);
      });
      $('#reports-tax-empty').hidden = (data.tax_breakdown || []).length !== 0;

      const promoBody = $('#reports-promos-body'); promoBody.replaceChildren();
      (data.promo_breakdown || []).forEach(item => {
        const row = document.createElement('tr');
        [`${item.product_name} · ${percent(item.promo_percent)}`, `${integer(item.quantity)} unit`, money(item.original_total), money(item.discount_total), money(item.final_total)].forEach((value, index) => {
          const cell = document.createElement('td'); cell.textContent = value;
          if (index > 0) cell.className = 'numeric';
          row.append(cell);
        });
        promoBody.append(row);
      });
      $('#reports-promos-empty').hidden = (data.promo_breakdown || []).length !== 0;
    }

    function setDetailsOpen(open) {
      const details = $('#reports-details');
      const toggle = $('#reports-details-toggle');
      details.hidden = !open;
      toggle.setAttribute('aria-expanded', String(open));
      toggle.textContent = open ? 'Sembunyikan Detail' : 'Lihat Detail Laporan';
      if (open) details.scrollIntoView({ behavior: 'smooth', block: 'start' });
      else $('#reports-summary').scrollIntoView({ behavior: 'smooth', block: 'start' });
    }

    async function loadReport(event) {
      event?.preventDefault();
      const from = $('#reports-from').value;
      const to = $('#reports-to').value;
      if (!from || !to || from > to) { message('Rentang tanggal tidak valid.'); return; }
      message('Menghitung kesimpulan keuangan dan rekonsiliasi batch...');
      $('#reports-details-toggle').disabled = true;
      try {
        const response = await window.MINIPOS_API.apiRequest('reports.summary', { query: { date_from: from, date_to: to } });
        const data = response.data;
        latestReport = data;
        setMoneyFields(data);
        setConclusion(data);
        renderProducts(data);
        renderBatches(data);
        renderSupplierDetails(data);
        renderBreakdowns(data);
        drawChart(data.by_day || []);
        $('#reports-details-toggle').disabled = false;

        const costingComplete = data.costing_complete === true && data.batch_reconciliation_complete === true;
        $('#reports-caveat').textContent = costingComplete
          ? 'Rekonsiliasi batch berhasil. Laba kotor = penjualan bersih setelah promo − HPP batch yang benar-benar terjual. Laba bersih operasional tercatat = laba kotor − OUT manual − barang expired − koreksi stok turun − beban operasional. Modal batch yang belum terjual tetap menjadi aset persediaan. PPN bukan pendapatan toko.'
          : 'PERHATIAN: ada HPP atau alokasi batch yang belum lengkap/belum cocok. Jangan menganggap laba operasional sebagai angka final sampai rekonsiliasi selesai.';
        message(`${integer(data.transaction_count)} transaksi · ${integer(data.items_sold)} unit terjual · ${costingComplete ? 'rekonsiliasi batch cocok' : 'rekonsiliasi perlu pemeriksaan'} · periode ${data.date_from} sampai ${data.date_to} · diperbarui ${data.generated_at}`);
      } catch (error) {
        latestReport = null;
        $('#reports-conclusion-title').textContent = 'Laporan tidak dapat dimuat';
        $('#reports-conclusion-text').textContent = error.message || 'Periksa koneksi dan hak akses database.';
        $('#reports-conclusion-status').textContent = 'Error';
        $('#reports-conclusion-status').className = 'report-status is-warning';
        message(error.message || 'Gagal menghitung laporan.');
      }
    }

    $('#reports-filter').addEventListener('submit', loadReport);
    $('#reports-details-toggle').addEventListener('click', () => setDetailsOpen($('#reports-details').hidden));
    $('#reports-details-close').addEventListener('click', () => setDetailsOpen(false));
    const auth = await window.MINIPOS_AUTH_READY;
    if (auth) await loadReport();
  });
})();
