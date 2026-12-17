const fs = require('fs');
const path = require('path');
const source = fs.readFileSync(path.resolve(__dirname, '../../web/assets/js/modules/transactions.js'), 'utf8');
const start = source.indexOf('    const pdfSafe = value =>');
const end = source.indexOf('    const closeReceipt =', start);
if (start < 0 || end < 0) throw new Error('PDF helper source was not found');
const helperSource = source.slice(start, end);

function assert(condition, message) {
  if (!condition) throw new Error(`FAIL: ${message}`);
  process.stdout.write(`PASS: ${message}\n`);
}

(async () => {
  let capturedBlob = null;
  let capturedFilename = null;
  const fakeDocument = {
    createElement: () => ({
      href: '',
      download: '',
      click() { capturedFilename = this.download; },
      remove() {},
    }),
    body: { append() {} },
  };
  const fakeURL = {
    createObjectURL(blob) { capturedBlob = blob; return 'blob:mini-pos-test'; },
    revokeObjectURL() {},
  };
  const fakeWindow = { setTimeout() {} };
  const rupiah = value => `Rp ${Number(value || 0).toLocaleString('id-ID')}`;
  const codeValue = value => {
    if (value === null || value === undefined) return '0';
    const text = String(value).trim();
    return (!text || text === '-' || text === '—' || text.toLowerCase() === 'null') ? '0' : text;
  };
  const codeLabel = (code, label) => `${codeValue(code)} — ${codeValue(label)}`;
  const factory = new Function('rupiah', 'document', 'window', 'URL', 'Blob', 'codeValue', 'codeLabel',
    `${helperSource}\nreturn downloadReceiptPdf;`);
  const downloadReceiptPdf = factory(rupiah, fakeDocument, fakeWindow, fakeURL, Blob, codeValue, codeLabel);

  downloadReceiptPdf({
    invoice_number: 'INV-20261217-001',
    created_at: '2026-12-17 16:30:00',
    cashier: 'Haliq',
    subtotal: 49300,
    discount_total: 3800,
    tax_percent: '12.00',
    tax_amount: 5916,
    total: 55216,
    paid: 60000,
    change_amount: 4784,
    items: [{
      product_code: 'BRG001',
      name: 'Indomie Goreng',
      quantity: 2,
      unit_price: 3500,
      subtotal: 7000,
      promo_percent: '10.00',
      discount_subtotal: 700,
      batch_allocations: [{ unit_cost: 7777, cost_total: 15554 }],
    }],
  });

  assert(capturedBlob && capturedBlob.type === 'application/pdf', 'PDF download creates an application/pdf Blob');
  assert(capturedFilename === 'Struk-INV-20261217-001.pdf', 'PDF filename contains the invoice number');
  const bytes = Buffer.from(await capturedBlob.arrayBuffer());
  const content = bytes.toString('latin1');
  assert(content.startsWith('%PDF-1.4'), 'Generated file has a PDF 1.4 header');
  assert(content.includes('xref') && content.includes('startxref') && content.includes('%%EOF'), 'PDF contains cross-reference and EOF records');
  assert((content.match(/\nxref\n/g) || []).length === 1, 'PDF contains exactly one cross-reference table');
  const startxref = Number(content.match(/startxref\n(\d+)/)?.[1]);
  assert(content.slice(startxref, startxref + 5) === 'xref\n', 'PDF startxref points to the cross-reference table');
  assert(content.includes('/BaseFont /Courier') && content.includes('/BaseFont /Courier-Bold'), 'PDF uses fixed-width thermal printer fonts');
  assert(content.includes('INV-20261217-001') && content.includes('DPP') && content.includes('Total Belanja'), 'PDF includes invoice and taxable base');
  assert(!content.includes('7777') && !content.includes('15554'), 'PDF excludes internal batch HPP/cost data');
  process.stdout.write('PASS: receipt PDF generation regression checks complete.\n');
})().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
