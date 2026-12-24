const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '../..');
const html = fs.readFileSync(path.join(root, 'web/pages/reports.html'), 'utf8');
const js = fs.readFileSync(path.join(root, 'web/assets/js/modules/reports.js'), 'utf8');
const css = fs.readFileSync(path.join(root, 'web/assets/css/style.css'), 'utf8');
function assert(condition, message) {
  if (!condition) throw new Error(`FAIL: ${message}`);
  process.stdout.write(`PASS: ${message}\n`);
}
assert(/id="reports-details"[^>]*hidden/.test(html), 'Full report detail is collapsed by default');
assert(/id="reports-details-toggle"[^>]*aria-expanded="false"/.test(html), 'Detail toggle starts in collapsed state');
assert(html.includes('id="reports-conclusion-title"') && html.includes('id="reports-conclusion-text"'), 'Summary-first page provides a clear conclusion');
for (const key of ['capital_batch_received_lifetime','capital_batch_received_period','items_sold','current_inventory_units','batch_sales_revenue_total','current_inventory_value','revenue','cogs','gross_profit','operating_result','discount_total','tax_collected','payment_total']) {
  assert(html.includes(`data-report="${key}"`), `Summary includes ${key}`);
}
assert(html.includes('id="reports-batches-body"') && html.includes('id="reports-tax-body"') && html.includes('id="reports-promos-body"'), 'Detail view includes batch, tax, and promo breakdowns');
assert(html.includes('id="reports-supplier-receipts-body"') && html.includes('id="reports-supplier-sales-body"'), 'Detail view includes supplier purchase receipts and supplier provenance for sales');
assert(html.includes('penambahan nilai persediaan') || html.includes('bukan beban HPP'), 'Supplier report explains purchases as inventory value, not immediate expense');
assert(js.includes('function renderSupplierDetails(data)') && js.includes('renderSupplierDetails(data);'), 'Report UI renders supplier purchase and sales trace details');
assert(js.includes('Supplier tidak tercatat (batch historis)'), 'Legacy batches without recorded supplier are labelled honestly');
assert(js.includes('details.hidden = !open') && js.includes("toggle.setAttribute('aria-expanded', String(open))"), 'Detail button correctly opens and closes full report');
assert(js.includes('data.costing_complete === true && data.batch_reconciliation_complete === true'), 'Conclusion is blocked when batch costing is incomplete');
assert(js.includes('Number(batch.manual_out_quantity || 0) + Number(batch.expired_quantity || 0)'), 'Batch quantities are added numerically, not concatenated as strings');
assert(css.includes('.report-details[hidden] { display: none !important; }'), 'Collapsed details stay hidden across themes and layouts');
console.log('PASS: Reports v3.0 summary/detail UI checks complete.');
