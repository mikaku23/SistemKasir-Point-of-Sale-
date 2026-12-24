'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '../..');
const read = file => fs.readFileSync(path.join(root, file), 'utf8');
const supplierHtml = read('web/pages/suppliers.html');
const supplierJs = read('web/assets/js/modules/suppliers.js');
const inventoryHtml = read('web/pages/inventory.html');
const inventoryJs = read('web/assets/js/modules/inventory.js');
const reportHtml = read('web/pages/reports.html');
const reportJs = read('web/assets/js/modules/reports.js');
const style = read('web/assets/css/style.css');
const app = read('web/assets/js/app.js');
const pages = [
  'web/dashboard.html','web/login.html','web/pages/products.html','web/pages/reports.html',
  'web/pages/transactions.html','web/pages/suppliers.html','web/pages/history.html','web/pages/inventory.html'
].map(read);

function ids(html) { return new Set([...html.matchAll(/\bid=["']([^"']+)["']/g)].map(m => m[1])); }
function checkSelectorIds(html, js, pattern, label) {
  const htmlIds = ids(html);
  const selectors = [...js.matchAll(pattern)].map(m => m[1]);
  const missing = [...new Set(selectors)].filter(id => !htmlIds.has(id));
  assert.deepEqual(missing, [], `${label} JS selectors must exist in HTML: ${missing.join(', ')}`);
}
checkSelectorIds(supplierHtml, supplierJs, /\$\(['"]#([^'"]+)['"]\)/g, 'Supplier');
checkSelectorIds(inventoryHtml, inventoryJs, /document\.querySelector\(['"]#([^'"]+)['"]\)/g, 'Inventory');

for (const text of ['Total batch diterima','Total unit diterima','Total unit tersisa','Total nilai pembelian','Nilai Pembelian']) {
  assert.ok(supplierHtml.includes(text) || supplierJs.includes(text), `Supplier GUI must include ${text}`);
}
for (const token of ['inventory.batches','inventory.batch_detail','purchase_value','remaining_value','quantity_received']) {
  assert.ok(supplierJs.includes(token), `Batch directory/detail GUI must use ${token}`);
}
for (const token of ['id="batch-search"','id="batch-supplier-filter"','id="batch-date-from"','id="batch-date-to"','id="batch-status-filter"','id="batch-detail-dialog"']) {
  assert.ok(supplierHtml.includes(token), `Batch GUI must expose ${token}`);
}

for (const token of ['inventory-sale-original','inventory-sale-promo','inventory-sale-final','inventory-current-cost','inventory-new-stock']) {
  assert.ok(inventoryHtml.includes(`id="${token}"`), `Inventory UI must expose ${token}`);
}
assert.ok(inventoryJs.includes("api.apiRequest('products.list'"), 'Inventory GUI must join product price/promo presentation data');
assert.ok(inventoryJs.includes('promo_percent') && inventoryJs.includes('final_price'), 'Stock IN UI must show active promo and final sale price');
assert.ok(inventoryJs.includes('suggestedCost') && inventoryJs.includes('return { noop: true }'), 'Adjustment UI must prefill current HPP and skip unchanged targets');
assert.ok(inventoryJs.includes('diurutkan dari ID terbaru'), 'Inventory index is sorted newest-first');

for (const key of ['inventory_losses','manual_out_cost','expired_loss','adjustment_loss','manual_out_quantity','expired_quantity','adjustment_down_quantity']) {
  assert.ok(reportHtml.includes(`data-report="${key}"`), `Financial report must display ${key}`);
}
assert.ok(reportJs.includes('OUT ${money(outLoss)}') && reportJs.includes('expired ${money(expiredLoss)}') && reportJs.includes('koreksi turun ${money(adjustmentLoss)}'), 'Financial conclusion explains all non-sales inventory losses');
assert.ok(reportHtml.includes('report-stock-burden-breakdown'), 'Financial summary has separate OUT/expired/adjustment cards');
assert.ok(style.includes('.report-primary-metrics { grid-template-columns: repeat(5'), 'Financial summary supports five primary cards');

for (const html of pages) {
  assert.ok(html.includes('MINI MART'), 'All Web GUI pages must use MINI MART branding');
  assert.ok(!html.includes('MINI POS'), 'No old MINI POS branding should remain in Web GUI pages');
  assert.ok(html.includes('v=6.7.0'), 'All Web GUI pages must request cache-busted v6.6 assets');
}
assert.ok(app.includes('MINI MART 6.7'), 'Help center branding/version must match v6.6');
assert.ok(!app.includes('MINI POS'), 'Visible Web application shell should no longer say MINI POS');
console.log('PASS: MINI MART v6.7 GUI supplier, batch, inventory, reporting and branding checks complete.');
