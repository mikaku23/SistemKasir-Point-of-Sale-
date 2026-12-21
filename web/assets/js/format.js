/* Shared MINI MART presentation formatters. Business arithmetic remains server-side. */
(() => {
  'use strict';

  const idr = value => {
    if (value === null || value === undefined || value === '') return 'Belum lengkap';
    let text = String(value).trim();
    let sign = '';
    if (text.startsWith('-')) { sign = '-'; text = text.slice(1); }
    if (!/^\d+(?:\.\d+)?$/.test(text)) return '—';

    let [wholeText, fractionText = ''] = text.split('.');
    let whole = BigInt(wholeText || '0');
    // Monetary display rounds to two decimals only when a real fractional
    // amount exists; ordinary Rupiah values stay clean (Rp20.000).
    const fraction = (fractionText + '000').slice(0, 3);
    let cents = BigInt(fraction.slice(0, 2));
    if (fraction[2] >= '5') cents += 1n;
    whole += cents / 100n;
    cents %= 100n;

    const grouped = new Intl.NumberFormat('id-ID', { maximumFractionDigits: 0 }).format(whole);
    const decimal = cents === 0n ? '' : `,${String(cents).padStart(2, '0')}`;
    return `${sign}Rp${grouped}${decimal}`;
  };

  // Missing identifier/code values are represented consistently as 0.
  // This is presentation-only; it never changes database values or calculations.
  const codeValue = value => {
    if (value === null || value === undefined) return '0';
    const text = String(value).trim();
    return (!text || text === '-' || text === '—' || text.toLowerCase() === 'null') ? '0' : text;
  };
  const codeLabel = (code, label) => `${codeValue(code)} — ${codeValue(label)}`;

  window.MINIPOS_FORMAT = Object.freeze({ idr, codeValue, codeLabel });
})();
