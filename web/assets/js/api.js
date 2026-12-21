/* Shared MINI MART API client. Business logic stays in Bash. */
(() => {
  'use strict';

  let csrfToken = null;
  let csrfPromise = null;

  async function ensureCsrfToken() {
    if (csrfToken) return;
    if (!csrfPromise) {
      csrfPromise = apiRequest('auth.me', { csrf: false }).then(payload => {
        if (!payload?.data?.csrf_token) throw new Error('CSRF token tidak tersedia.');
      }).finally(() => { csrfPromise = null; });
    }
    await csrfPromise;
  }

  async function apiRequest(action, options = {}) {
    const method = String(options.method || 'GET').toUpperCase();
    if (method === 'POST' && options.csrf !== false && action !== 'auth.login' && !csrfToken) {
      await ensureCsrfToken();
    }
    const headers = { Accept: 'application/json' };
    const init = { method, credentials: 'same-origin', headers };

    if (options.body !== undefined) {
      headers['Content-Type'] = 'application/json';
      init.body = JSON.stringify(options.body);
    }
    if (method === 'POST' && options.csrf !== false && csrfToken) {
      headers['X-CSRF-Token'] = csrfToken;
    }

    const params = new URLSearchParams();
    params.set('action', String(action));
    const query = options.query && typeof options.query === 'object' ? options.query : {};
    for (const [key, value] of Object.entries(query)) {
      if (value === undefined || value === null) continue;
      params.set(key, String(value));
    }

    const response = await fetch(`/cgi-bin/api.cgi?${params.toString()}`, init);
    let payload;
    try {
      payload = await response.json();
    } catch {
      throw new Error(`Respons server tidak valid (${response.status}).`);
    }

    if (payload?.data?.csrf_token) csrfToken = payload.data.csrf_token;
    if (!response.ok || !payload.ok) {
      if (response.status === 401 && !location.pathname.endsWith('/login.html')) {
        location.href = '/login.html';
      }
      throw new Error(payload.message || 'Permintaan gagal.');
    }
    return payload;
  }

  window.MINIPOS_API = { apiRequest };
})();
