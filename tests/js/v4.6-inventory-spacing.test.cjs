const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '../..');
const html = fs.readFileSync(path.join(root, 'web/pages/inventory.html'), 'utf8');
function assert(ok, message) {
  if (!ok) throw new Error(`FAIL: ${message}`);
  console.log(`PASS: ${message}`);
}
assert(html.includes('.inventory-page .panel + .panel { margin-top:24px; }'), 'Inventory panels have a clear 24px desktop gutter');
assert(html.includes('.inventory-page .panel + .panel { margin-top:18px; }'), 'Inventory panels retain separation on small screens');
assert(html.includes('v=6.7.0'), 'Inventory page loads versioned v6.6 assets');
assert((html.match(/class="panel"/g) || []).length === 2, 'Inventory has the expected stock-list and movement-history panels');
console.log('PASS: MINI MART v6.6 inventory spacing regression checks complete.');
