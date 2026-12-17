const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '../..');
const app = fs.readFileSync(path.join(root, 'web/assets/js/app.js'), 'utf8');
const css = fs.readFileSync(path.join(root, 'web/assets/css/style.css'), 'utf8');
const reports = fs.readFileSync(path.join(root, 'web/pages/reports.html'), 'utf8');
const login = fs.readFileSync(path.join(root, 'web/login.html'), 'utf8');
const txHtml = fs.readFileSync(path.join(root, 'web/pages/transactions.html'), 'utf8');
const txJs = fs.readFileSync(path.join(root, 'web/assets/js/modules/transactions.js'), 'utf8');
const pages = [
  'web/dashboard.html', 'web/pages/products.html', 'web/pages/inventory.html',
  'web/pages/transactions.html', 'web/pages/history.html', 'web/pages/reports.html', 'web/pages/suppliers.html',
].map(file => fs.readFileSync(path.join(root, file), 'utf8'));
function assert(ok, message) { if (!ok) throw new Error(`FAIL: ${message}`); console.log(`PASS: ${message}`); }
assert(app.includes('setupHelpCenter()') && app.includes('PUSAT BANTUAN / MINI POS 6.1'), 'Help center is initialized through the shared shell');
assert(app.includes("document.querySelector('.topbar-actions, .login-utility-actions')"), 'Help and theme actions support authenticated pages and login');
assert(login.includes('login-utility-actions'), 'Login page exposes theme/help toolbar');
assert(app.includes('data-system-status') && app.includes('Backend Bash + MariaDB'), 'Shared sidebar status identifies backend and database');
assert(app.includes("logout.textContent = 'Keluar'"), 'Sidebar logout label is normalized');
assert(app.includes('normalizeAdminChip') && app.includes('admin-avatar'), 'Admin identity is normalized consistently');
assert(css.includes('.inventory-page .inventory-metric') && css.includes('.transactions-page .setting-card'), 'Problematic inventory and transaction cards have explicit theme-safe rules');
assert(css.includes(':root[data-theme="dark"] .inventory-page .inventory-metric'), 'Dark theme card surface override is present');
assert(css.includes('html, body, body * { font-family: var(--ui-font) !important; }'), 'UI uses one consistent font family');
assert(!reports.includes('report-equation-panel') && !reports.includes('Bagaimana keuntungan dihitung?'), 'Profit formula is not shown on reports page');
assert(app.includes('Bagaimana keuntungan dihitung?') && app.includes('HPP berbasis batch FEFO'), 'Profit formula remains in the help center');
assert(txHtml.includes('id="receipt-download"') && txHtml.includes('id="receipt-print"'), 'Receipt dialog has download and print actions');
assert(txJs.includes("downloadButton?.addEventListener('click'") && txJs.includes("printButton?.addEventListener('click'"), 'Receipt actions are wired safely');
assert(txJs.includes("if (!downloadButton && receiptActions)"), 'Download PDF action is restored dynamically if missing from old receipt markup');
assert(txJs.includes("/BaseFont /Courier >>") && txJs.includes('type: \'pair\''), 'PDF uses fixed-width thermal font and aligned amount columns');
assert(!txJs.includes('batch.unit_cost') && !txJs.includes('Modal/unit'), 'Customer receipt does not expose internal HPP');
assert(pages.every(page => page.includes('v=6.1.0')), 'Every authenticated page uses the 6.1 cache buster');
assert(pages.every(page => page.includes('class=\"sidebar-bottom\"') && page.includes('data-system-status')), 'Every authenticated page ships the same sidebar connection-status structure');
assert(pages.every(page => page.includes('class=\"nav-caption\"')), 'Every authenticated page uses the same sidebar navigation caption');
console.log('PASS: MINI POS legacy UI regression checks complete.');
