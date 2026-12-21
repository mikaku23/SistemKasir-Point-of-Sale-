# MINI POS v5.3.0 — Supplier-aware financial details

## Accounting treatment
- Supplier receipts are recorded as inventory acquisitions (batch quantity received × unit acquisition cost).
- The receipt value is disclosed in report details and is not subtracted immediately from revenue or operating profit. It is a recorded acquisition value, not proof of cash settlement; supplier payable/payment status is not part of this release.
- COGS remains recognized only when FEFO batch units are sold. Non-sale stock reductions retain their existing loss treatment.
- Supplier provenance is attached to report details through the actual batch allocations consumed by each customer sale. A sale can therefore show multiple suppliers when FEFO consumes multiple batches.

## Report additions
- Detailed supplier receipt register for the selected date range: supplier, batch, product, quantity, unit cost, purchase value, expiry, and receiving operator.
- Supplier origin per sales invoice and allocated batch: invoice, supplier, product, quantity allocated, sales allocation, HPP, and allocated gross profit.
- Supplier details included in the batch profitability table and CLI report detail.
- Historical batches without a supplier are explicitly labelled as historical/unrecorded; no supplier is inferred.

## UI
- Increased spacing between supplier summary cards and supplier directory table.
- Report supplier detail tables are responsive with horizontal scrolling on narrow screens.

## Database
- No new schema migration is required. v5.3 uses the existing `suppliers.supplier_id` batch relationship introduced in v5.0.

## Tests
- Extended report module and UI tests for supplier purchase disclosure and FEFO supplier traceability.
