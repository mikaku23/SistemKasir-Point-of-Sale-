/* Shared authenticated application shell. */
(() => {
  'use strict';

  // Theme state is client-side presentation only; it never affects business logic.
  const root = document.documentElement;
  const savedTheme = (() => { try { return localStorage.getItem('mini-pos-theme'); } catch { return null; } })();
  const preferredTheme = window.matchMedia?.('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
  const setTheme = theme => {
    const next = theme === 'dark' ? 'dark' : 'light';
    root.dataset.theme = next;
    document.querySelectorAll('[data-theme-icon]').forEach(node => { node.textContent = next === 'dark' ? '☾' : '☼'; });
    document.querySelectorAll('[data-theme-toggle]').forEach(node => node.setAttribute('aria-label', next === 'dark' ? 'Aktifkan tema terang' : 'Aktifkan tema gelap'));
    try { localStorage.setItem('mini-pos-theme', next); } catch { /* Storage may be disabled; theme still works this session. */ }
  };
  setTheme(savedTheme || preferredTheme);
  document.querySelectorAll('[data-theme-toggle]').forEach(button => button.addEventListener('click', () => setTheme(root.dataset.theme === 'dark' ? 'light' : 'dark')));

  if (document.body?.dataset.page === 'login') {
    window.MINIPOS_AUTH_READY = Promise.resolve(null);
    return;
  }

  // Expose a single readiness promise so page modules cannot race auth.me and
  // attempt a CSRF-protected POST before the CSRF token has been loaded.
  window.MINIPOS_AUTH_READY = (async () => {
    try {
      const result = await window.MINIPOS_API.apiRequest('auth.me');
      const name = document.querySelector('[data-admin-name]');
      if (name) name.textContent = result.data.username;

      const logout = document.querySelector('[data-logout]');
      if (logout) {
        logout.addEventListener('click', async () => {
          logout.disabled = true;
          try {
            await window.MINIPOS_API.apiRequest('auth.logout', {
              method: 'POST', body: {},
            });
          } catch (error) {
            // A stale session should still return the user to the login screen.
            console.error('Logout request failed:', error);
          } finally {
            window.location.href = '/login.html';
          }
        });
      }
      return result.data;
    } catch (error) {
      window.location.href = '/login.html';
      return null;
    }
  })();
})();
