'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.resolve(__dirname, '../..');
const html = fs.readFileSync(path.join(root, 'web/pages/inventory.html'), 'utf8');
const js = fs.readFileSync(path.join(root, 'web/assets/js/modules/inventory.js'), 'utf8');
const cli = fs.readFileSync(path.join(root, 'cli/modules/inventory.sh'), 'utf8');

const ids = [...html.matchAll(/\bid=["']([^"']+)["']/g)].map(match => match[1]);
assert.equal(new Set(ids).size, ids.length, 'Inventory HTML IDs must be unique');
const idSet = new Set(ids);
const selectors = [...js.matchAll(/document\.querySelector\(["']#([^"']+)["']\)/g)].map(match => match[1]);
const missing = [...new Set(selectors)].filter(id => !idSet.has(id));
assert.deepEqual(missing, [], `JavaScript selectors missing from HTML: ${missing.join(', ')}`);

for (const token of [
  'data-page="inventory"',
  'id="inventory-table-body"',
  'id="inventory-history-body"',
  'id="inventory-low-stock"',
  'id="inventory-unit-cost"',
  'id="inventory-new-stock"',
  'id="inventory-notes"',
  'id="inventory-history-type"',
]) assert.ok(html.includes(token), `HTML must include ${token}`);

for (const action of ['inventory.list', 'inventory.history', 'inventory.add', 'inventory.issue', 'inventory.adjust']) {
  assert.ok(js.includes(action), `JavaScript must call ${action}`);
}
assert.ok(js.includes('window.confirm('), 'Inventory mutations require user confirmation');
assert.ok(!/\.innerHTML\s*=/.test(js), 'Inventory UI must not render untrusted content through innerHTML');
assert.ok(js.includes('BigInt('), 'Large Rupiah values must not be rounded through Number during display formatting');
assert.ok(js.includes('product.average_cost === null && BigInt(String(product.stock)) > 0n'), 'Only positive unvalued stock should be reported as unvalued');
assert.ok(html.includes('/assets/js/modules/inventory.js'), 'Inventory page must load its own UI module');
assert.ok(cli.includes('cli_inventory__history') && cli.includes('[7] Riwayat pergerakan stok'), 'CLI must expose stock movement audit history');
assert.ok(cli.includes('.username') && cli.includes('.transaction_id'), 'CLI history must show the actor and linked sale reference');

console.log(`PASS: Inventory UI references ${new Set(selectors).size} unique HTML IDs; forms/actions and safe rendering checks pass.`);
