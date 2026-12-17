# MINI POS v4.3 — UI shell, connection status, and thermal receipt

## Shared application shell
Every authenticated page builds its sidebar from the same navigation definition in `web/assets/js/app.js`. The active item is selected using `body[data-page]`. The sidebar footer has one connection indicator and one logout action.

## Connection indicator
The frontend calls `GET /cgi-bin/api.cgi?action=system.health`. This unauthenticated endpoint returns only a minimal connected/unavailable state and runs `db_ping` through the same MariaDB configuration used by the application. It does not disclose database credentials or server details.

## Receipt
The customer receipt uses a high-contrast, fixed-width thermal style, sized for an 80 mm roll. HPP, cost, batch IDs, and internal stock valuation data are not shown. Download PDF is generated with the built-in Courier and Courier-Bold PDF Type 1 fonts. The PDF cross-reference table is emitted once, with byte-compatible ASCII content.

## Database
No schema changes are introduced in v4.3.0. Keep the current v3.0 database as-is.
