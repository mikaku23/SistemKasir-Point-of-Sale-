# Team Tasks — MINI POS

| Member | Module | Technical name | Primary files |
|---|---|---|---|
| Haliq | Core, Auth, Transactions, Dashboard, shared UI/integration | `core`, `auth`, `transactions`, `dashboard` | `lib/core/`, `lib/bootstrap.sh`, `lib/modules/transactions.sh`, `lib/modules/dashboard.sh`, shared `bin/`, `cli/`, `web/`, API |
| Bahram | Manajemen Barang | `products` | `lib/modules/products.sh`, `cli/modules/products.sh`, `lib/api/routes/products.sh`, `web/pages/products.html`, `web/assets/js/modules/products.js` |
| Rafis | Pengelolaan Stok | `inventory` | `lib/modules/inventory.sh`, `cli/modules/inventory.sh`, `lib/api/routes/inventory.sh`, `web/pages/inventory.html`, `web/assets/js/modules/inventory.js` |
| Hasan | Riwayat Transaksi | `history` | `lib/modules/history.sh`, `cli/modules/history.sh`, `lib/api/routes/history.sh`, `web/pages/history.html`, `web/assets/js/modules/history.js` |
| Haikal | Laporan dan pencatatan beban operasional (perluasan lingkup) | `reports` + expenses | `lib/modules/reports.sh`, `cli/modules/reports.sh`, `lib/api/routes/reports.sh`, `web/pages/reports.html`, `web/assets/js/modules/reports.js` |

## File ownership rules

- Haliq coordinates `lib/core/db.sh`, `lib/bootstrap.sh`, database schema, authentication, shared API routing, shared CSS and shared JavaScript.
- Each member owns the files for their module.
- Request changes to shared files through an Issue or team discussion; do not silently overwrite another member's work.
- All modules use the same MySQL schema and the same database helper contract.
- Every module must support the CLI and Web GUI by the end of the project, even if a member starts with CLI/business logic first.
- Changes are integrated through Pull Requests to `main`.

## Finance extension coordinated by Haliq

- Haliq owns the schema, transaction HPP snapshot, atomic sale/stock decrement, dashboard aggregates, and shared API integration.
- Rafis owns inventory receipts/issues/adjustments and moving weighted-average cost updates.
- Haikal's original Reports prompt is read-oriented. The user's additional requirement expands this scope: Haikal must also coordinate a controlled operating-expense entry/void workflow with Haliq, or explicitly report the remaining gap; do not silently treat an empty expense table as proof that no expenses occurred.
- Reports must use immutable transaction HPP snapshots and must never subtract `SALE` stock movements a second time.


## Status hasil integrasi paket final (16 Desember 2026)

- History: business logic, CLI, GET routes, Web/JS, dan mock tests tersedia. Fungsi canonical: `history_list` dan `history_detail`.
- Reports: fungsi canonical `report_daily` dan extension `reports_summary` untuk rentang tanggal; CLI, GET routes, Web/JS, serta mock tests tersedia.
- Shared UI: Clear Liquid Glass tokens, Light/Dark theme toggle, responsive shell, History/Reports pages.
- Batas verifikasi: belum ada klaim tes end-to-end MySQL/Apache pada mesin pengguna. Lakukan uji nyata di Ubuntu + Apache sebelum dipakai operasional.
