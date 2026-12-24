const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '../..');
const read = file => fs.readFileSync(path.join(root, file), 'utf8');
const css = read('web/assets/css/style.css');
const html = read('web/pages/inventory.html');
const pages = ['web/login.html','web/dashboard.html','web/pages/products.html','web/pages/inventory.html','web/pages/transactions.html','web/pages/history.html','web/pages/reports.html','web/pages/suppliers.html'].map(read);
function assert(ok, message) { if (!ok) throw new Error(`FAIL: ${message}`); console.log(`PASS: ${message}`); }
assert(html.includes('id="inventory-summary-metrics"'), 'Inventory metric cards have a dedicated stable container');
assert(!/\.inventory-metric\s*\{[^}]*background\s*:/s.test(html), 'Inventory page-local CSS no longer overrides card background');
assert(css.includes('html[data-theme="dark"] body.inventory-page #inventory-summary-metrics > article.inventory-metric'), 'Dark mode uses a final high-specificity inventory-card override');
assert(css.includes('background-color: #17263d !important;') && css.includes('background-image: linear-gradient(145deg, #1c2e49, #142238) !important;'), 'Dark inventory cards have an explicit opaque dark surface');
assert(css.includes('> span {\n  color: #c5d1e2 !important;'), 'Dark inventory labels have readable contrast');
assert(css.includes('> strong {\n  color: #f8fbff !important;'), 'Dark inventory values have readable contrast');
assert(pages.every(page => page.includes('v=6.7.0')), 'Every page uses the 6.6 cache token');
console.log('PASS: MINI MART v6.6 theme regression checks complete.');
