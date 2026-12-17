'use strict';
const assert = require('node:assert/strict');
const path = require('node:path');

global.window = {};
global.location = { pathname: '/pages/products.html', href: '' };
const requests = [];
global.fetch = async (url, init) => {
  requests.push({ url, init });
  const action = new URL(url, 'https://example.test').searchParams.get('action');
  const responseBody = action === 'auth.me'
    ? { ok: true, message: 'Session aktif', data: { csrf_token: 'csrf-test-token' } }
    : action === 'products.create'
      ? { ok: true, message: 'Tersimpan', data: { id: 5 } }
      : action === 'products.list'
        ? { ok: true, message: 'Daftar', data: [] }
        : { ok: false, message: 'Duplicate', data: null };
  return {
    ok: action !== 'products.duplicate',
    status: action === 'products.duplicate' ? 409 : 200,
    json: async () => responseBody,
  };
};

require(path.join(__dirname, '../../web/assets/js/api.js'));
(async () => {
  await window.MINIPOS_API.apiRequest('products.create', {
    method: 'POST', body: { product_code: 'A-1' },
  });
  assert.equal(requests.length, 2, 'POST should first fetch auth.me when CSRF is not yet known');
  assert.equal(new URL(requests[0].url, 'https://example.test').searchParams.get('action'), 'auth.me');
  assert.equal(requests[1].init.headers['X-CSRF-Token'], 'csrf-test-token');
  assert.equal(requests[1].init.headers['Content-Type'], 'application/json');
  assert.deepEqual(JSON.parse(requests[1].init.body), { product_code: 'A-1' });
  assert.equal(requests[1].init.credentials, 'same-origin');

  await window.MINIPOS_API.apiRequest('products.list', {
    query: { search: 'kopi susu & teh', status: 'active', low_stock: 0, ignored: null },
  });
  const get = requests[2];
  const url = new URL(get.url, 'https://example.test');
  assert.equal(url.searchParams.get('action'), 'products.list');
  assert.equal(url.searchParams.get('search'), 'kopi susu & teh');
  assert.equal(url.searchParams.get('status'), 'active');
  assert.equal(url.searchParams.get('low_stock'), '0');
  assert.equal(url.searchParams.has('ignored'), false);
  assert.equal(get.init.method, 'GET');

  await assert.rejects(
    window.MINIPOS_API.apiRequest('products.duplicate'),
    /Duplicate/,
  );
  console.log('PASS: API client serializes query parameters and automatically protects POST with CSRF.');
})().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
