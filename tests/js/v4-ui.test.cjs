const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '../..');
const app = fs.readFileSync(path.join(root, 'web/assets/js/app.js'), 'utf8');
const css = fs.readFileSync(path.join(root, 'web/assets/css/style.css'), 'utf8');
const inventory = fs.readFileSync(path.join(root, 'web/pages/inventory.html'), 'utf8');
const transactionsHtml = fs.readFileSync(path.join(root, 'web/pages/transactions.html'), 'utf8');
const transactionsJs = fs.readFileSync(path.join(root, 'web/assets/js/modules/transactions.js'), 'utf8');
const reports = fs.readFileSync(path.join(root, 'web/pages/reports.html'), 'utf8');
function assert(condition, message) {
  if (!condition) throw new Error(`FAIL: ${message}`);
  process.stdout.write(`PASS: ${message}\n`);
}
assert(app.includes('data-help-open') && app.includes('PUSAT BANTUAN'), 'Shared help button and help center are injected');
assert(app.includes('HPP berbasis batch FEFO') && app.includes('Modal seluruh batch'), 'Core FEFO profit formula is present in help center');
assert(app.includes('data-system-status') && app.includes('Sistem terhubung') && app.includes('Tidak terhubung'), 'Sidebar connection status supports connected and offline states');
assert(app.includes('Backend Bash + MariaDB'), 'Connection status identifies the CGI/Bash and database backend');
assert(app.includes('normalizeAdminChip') && app.includes('data-admin-name'), 'Admin identity is normalized across authenticated pages');
assert(inventory.includes('id="inventory-summary-metrics"') && css.includes('html[data-theme="dark"] body.inventory-page #inventory-summary-metrics > article.inventory-metric'), 'Inventory summary cards use the dedicated theme-safe container and final dark override');
assert(transactionsHtml.includes('id="receipt-download"'), 'Receipt dialog includes a PDF download action');
assert(transactionsHtml.includes('var(--surface),var(--surface-soft)'), 'PPN/promotion cards use theme-aware surfaces');
assert(transactionsJs.includes('const downloadReceiptPdf = detail =>'), 'Receipt PDF generation is implemented locally');
assert(transactionsJs.includes("pair('DPP'"), 'Receipt shows the taxable base when PPN is active');
assert(transactionsJs.includes("new Blob([pdf], { type: 'application/pdf' })"), 'Receipt download creates a PDF Blob');
assert(transactionsJs.includes("downloadButton?.addEventListener('click'"), 'Receipt PDF download button is wired');
assert(!transactionsJs.includes('batch.unit_cost') && !transactionsJs.includes('Modal/unit'), 'Customer receipt does not disclose internal batch cost');
assert(!reports.includes('report-equation-panel') && !reports.includes('RUMUS INTI'), 'Report page stays summary-first; formula is moved to help');
console.log('PASS: MINI POS legacy UI regression checks complete.');
