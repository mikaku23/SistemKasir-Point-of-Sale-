#!/bin/bash
# MINI POS — sales, batch profitability and inventory valuation report.
# All figures are sourced from immutable transaction/batch movement snapshots.
[[ "${_MINI_POS_REPORTS_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_REPORTS_LOADED=1

reports__error() { printf 'reports: %s\n' "$1" >&2; }
reports__date() {
    local value="${1-}" normalized
    [[ "$value" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || return 1
    normalized="$(date -d "$value" +%F 2>/dev/null)" || return 1
    [[ "$normalized" == "$value" ]] || return 1
    printf '%s' "$value"
}

reports_summary() {
    (( $# == 2 )) || { reports__error 'penggunaan: reports_summary <tanggal_awal> <tanggal_akhir>'; return 1; }
    local from to sales_complete inventory_complete sql result
    from="$(reports__date "$1")" || { reports__error 'tanggal awal tidak valid; gunakan YYYY-MM-DD.'; return 1; }
    to="$(reports__date "$2")" || { reports__error 'tanggal akhir tidak valid; gunakan YYYY-MM-DD.'; return 1; }
    [[ "$from" < "$to" || "$from" == "$to" ]] || { reports__error 'tanggal awal tidak boleh melewati tanggal akhir.'; return 1; }

    sales_complete="NOT EXISTS (
      SELECT 1 FROM transactions tx
      WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}', INTERVAL 1 DAY)
        AND (NOT EXISTS (SELECT 1 FROM transaction_details td WHERE td.transaction_id=tx.id)
          OR EXISTS (SELECT 1 FROM transaction_details td WHERE td.transaction_id=tx.id AND td.cost_subtotal IS NULL))
    ) AND NOT EXISTS (
      SELECT 1 FROM stock_movements smc
      WHERE smc.created_at >= '${from} 00:00:00' AND smc.created_at < DATE_ADD('${to}', INTERVAL 1 DAY)
        AND smc.movement_type='SALE'
        AND (smc.cost_total IS NULL OR (SELECT COALESCE(SUM(bdc.quantity),0) FROM stock_movement_batch_details bdc WHERE bdc.movement_id=smc.id)<>smc.quantity)
    )"
    inventory_complete="NOT EXISTS (
      SELECT 1 FROM stock_movements smc
      WHERE smc.created_at >= '${from} 00:00:00' AND smc.created_at < DATE_ADD('${to}', INTERVAL 1 DAY)
        AND (smc.movement_type IN ('OUT','EXPIRED') OR (smc.movement_type='ADJUSTMENT' AND smc.stock_after < smc.stock_before))
        AND (smc.cost_total IS NULL OR (SELECT COALESCE(SUM(bdc.quantity),0) FROM stock_movement_batch_details bdc WHERE bdc.movement_id=smc.id)<>smc.quantity)
    )"

    sql="SELECT JSON_OBJECT(
      'date_from','${from}','date_to','${to}',
      'transaction_count',(SELECT COUNT(*) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)),
      'items_sold',(SELECT COALESCE(SUM(td.quantity),0) FROM transaction_details td JOIN transactions tx ON tx.id=td.transaction_id WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)),
      'batch_received_count_period',(SELECT COUNT(*) FROM inventory_batches brp WHERE brp.received_at >= '${from} 00:00:00' AND brp.received_at < DATE_ADD('${to}',INTERVAL 1 DAY)),
      'batch_received_quantity_period',(SELECT COALESCE(SUM(brp.quantity_received),0) FROM inventory_batches brp WHERE brp.received_at >= '${from} 00:00:00' AND brp.received_at < DATE_ADD('${to}',INTERVAL 1 DAY)),
      'capital_batch_received_period',(SELECT COALESCE(SUM(ROUND(brp.quantity_received*brp.unit_cost,0)),0) FROM inventory_batches brp WHERE brp.received_at >= '${from} 00:00:00' AND brp.received_at < DATE_ADD('${to}',INTERVAL 1 DAY)),
      'batch_count_lifetime',(SELECT COUNT(*) FROM inventory_batches bcl),
      'batch_quantity_received_lifetime',(SELECT COALESCE(SUM(bcl.quantity_received),0) FROM inventory_batches bcl),
      'capital_batch_received_lifetime',(SELECT COALESCE(SUM(ROUND(bcl.quantity_received*bcl.unit_cost,0)),0) FROM inventory_batches bcl),
      'gross_sales',(SELECT COALESCE(SUM(tx.subtotal + tx.discount_total),0) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)),
      'discount_total',(SELECT COALESCE(SUM(tx.discount_total),0) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)),
      'revenue',(SELECT COALESCE(SUM(tx.subtotal),0) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)),
      'tax_collected',(SELECT COALESCE(SUM(tx.tax_amount),0) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)),
      'payment_total',(SELECT COALESCE(SUM(tx.total),0) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)),
      'cash_tendered',(SELECT COALESCE(SUM(tx.paid),0) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)),
      'change_returned',(SELECT COALESCE(SUM(tx.change_amount),0) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)),
      'sales_costing_complete',(${sales_complete}),
      'inventory_costing_complete',(${inventory_complete}),
      'costing_complete',((${sales_complete}) AND (${inventory_complete})),
      'cogs',CASE WHEN (${sales_complete}) THEN (SELECT COALESCE(SUM(td.cost_subtotal),0) FROM transaction_details td JOIN transactions tx ON tx.id=td.transaction_id WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)) ELSE NULL END,
      'gross_profit',CASE WHEN (${sales_complete}) THEN (
        (SELECT COALESCE(SUM(tx.subtotal),0) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY))
        -(SELECT COALESCE(SUM(td.cost_subtotal),0) FROM transaction_details td JOIN transactions tx ON tx.id=td.transaction_id WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY))
      ) ELSE NULL END,
      'gross_margin_percent',CASE WHEN (${sales_complete}) AND (SELECT COALESCE(SUM(tx.subtotal),0) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY))>0 THEN ROUND(((SELECT COALESCE(SUM(tx.subtotal),0) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY))-(SELECT COALESCE(SUM(td.cost_subtotal),0) FROM transaction_details td JOIN transactions tx ON tx.id=td.transaction_id WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)))/(SELECT SUM(tx.subtotal) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY))*100,2) ELSE NULL END,
      'stock_in_quantity',(SELECT COALESCE(SUM(smi.quantity),0) FROM stock_movements smi WHERE smi.created_at >= '${from} 00:00:00' AND smi.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND smi.movement_type='IN'),
      'stock_in_cost',(SELECT COALESCE(SUM(smi.cost_total),0) FROM stock_movements smi WHERE smi.created_at >= '${from} 00:00:00' AND smi.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND smi.movement_type='IN'),
      'operating_expenses',(SELECT COALESCE(SUM(oe.amount),0) FROM operating_expenses oe WHERE oe.expense_date BETWEEN '${from}' AND '${to}' AND oe.is_voided=0),
      'manual_out_cost',CASE WHEN (${inventory_complete}) THEN (SELECT COALESCE(SUM(smo.cost_total),0) FROM stock_movements smo WHERE smo.created_at >= '${from} 00:00:00' AND smo.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND smo.movement_type='OUT') ELSE NULL END,
      'manual_out_quantity',(SELECT COALESCE(SUM(smo.quantity),0) FROM stock_movements smo WHERE smo.created_at >= '${from} 00:00:00' AND smo.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND smo.movement_type='OUT'),
      'expired_loss',CASE WHEN (${inventory_complete}) THEN (SELECT COALESCE(SUM(sme.cost_total),0) FROM stock_movements sme WHERE sme.created_at >= '${from} 00:00:00' AND sme.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND sme.movement_type='EXPIRED') ELSE NULL END,
      'expired_quantity',(SELECT COALESCE(SUM(sme.quantity),0) FROM stock_movements sme WHERE sme.created_at >= '${from} 00:00:00' AND sme.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND sme.movement_type='EXPIRED'),
      'adjustment_loss',CASE WHEN (${inventory_complete}) THEN (SELECT COALESCE(SUM(sma.cost_total),0) FROM stock_movements sma WHERE sma.created_at >= '${from} 00:00:00' AND sma.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND sma.movement_type='ADJUSTMENT' AND sma.stock_after<sma.stock_before) ELSE NULL END,
      'adjustment_down_quantity',(SELECT COALESCE(SUM(sma.quantity),0) FROM stock_movements sma WHERE sma.created_at >= '${from} 00:00:00' AND sma.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND sma.movement_type='ADJUSTMENT' AND sma.stock_after<sma.stock_before),
      'inventory_losses',CASE WHEN (${inventory_complete}) THEN (
        (SELECT COALESCE(SUM(smo.cost_total),0) FROM stock_movements smo WHERE smo.created_at >= '${from} 00:00:00' AND smo.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND smo.movement_type='OUT')
        +(SELECT COALESCE(SUM(sme.cost_total),0) FROM stock_movements sme WHERE sme.created_at >= '${from} 00:00:00' AND sme.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND sme.movement_type='EXPIRED')
        +(SELECT COALESCE(SUM(sma.cost_total),0) FROM stock_movements sma WHERE sma.created_at >= '${from} 00:00:00' AND sma.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND sma.movement_type='ADJUSTMENT' AND sma.stock_after<sma.stock_before)
      ) ELSE NULL END,
      'operating_result',CASE WHEN ((${sales_complete}) AND (${inventory_complete})) THEN (
        (SELECT COALESCE(SUM(tx.subtotal),0) FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY))
        -(SELECT COALESCE(SUM(td.cost_subtotal),0) FROM transaction_details td JOIN transactions tx ON tx.id=td.transaction_id WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY))
        -(SELECT COALESCE(SUM(oe.amount),0) FROM operating_expenses oe WHERE oe.expense_date BETWEEN '${from}' AND '${to}' AND oe.is_voided=0)
        -(SELECT COALESCE(SUM(smo.cost_total),0) FROM stock_movements smo WHERE smo.created_at >= '${from} 00:00:00' AND smo.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND smo.movement_type='OUT')
        -(SELECT COALESCE(SUM(sme.cost_total),0) FROM stock_movements sme WHERE sme.created_at >= '${from} 00:00:00' AND sme.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND sme.movement_type='EXPIRED')
        -(SELECT COALESCE(SUM(sma.cost_total),0) FROM stock_movements sma WHERE sma.created_at >= '${from} 00:00:00' AND sma.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND sma.movement_type='ADJUSTMENT' AND sma.stock_after<sma.stock_before)
      ) ELSE NULL END,
      'current_inventory_value',(SELECT COALESCE(ROUND(SUM(ib.quantity_remaining*ib.unit_cost),0),0) FROM inventory_batches ib WHERE ib.quantity_remaining>0 AND (ib.expires_on IS NULL OR ib.expires_on>=CURDATE())),
      'current_inventory_units',(SELECT COALESCE(SUM(ib.quantity_remaining),0) FROM inventory_batches ib WHERE ib.quantity_remaining>0 AND (ib.expires_on IS NULL OR ib.expires_on>=CURDATE())),
      'tax_breakdown',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('tax_percent',x.tax_percent,'transaction_count',x.transaction_count,'tax_base',x.tax_base,'tax_amount',x.tax_amount,'payment_total',x.payment_total)) FROM (
        SELECT tx.tax_percent_snapshot AS tax_percent,COUNT(*) AS transaction_count,SUM(tx.subtotal) AS tax_base,SUM(tx.tax_amount) AS tax_amount,SUM(tx.total) AS payment_total
        FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) GROUP BY tx.tax_percent_snapshot ORDER BY tx.tax_percent_snapshot
      ) x),JSON_ARRAY()),
      'promo_breakdown',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('product_name',x.product_name,'promo_percent',x.promo_percent,'quantity',x.quantity,'original_total',x.original_total,'discount_total',x.discount_total,'final_total',x.final_total)) FROM (
        SELECT td.product_name_snapshot AS product_name,td.promo_percent_snapshot AS promo_percent,SUM(td.quantity) AS quantity,
          SUM(td.original_unit_price*td.quantity) AS original_total,SUM(td.discount_subtotal) AS discount_total,SUM(td.subtotal) AS final_total
        FROM transaction_details td JOIN transactions tx ON tx.id=td.transaction_id
        WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) AND td.promo_percent_snapshot>0
        GROUP BY td.product_name_snapshot,td.promo_percent_snapshot ORDER BY td.product_name_snapshot,td.promo_percent_snapshot
      ) x),JSON_ARRAY()),
      'top_products',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('product_name',x.product_name,'quantity',x.quantity,'revenue',x.revenue,'cogs',x.cogs,'gross_profit',x.gross_profit)) FROM (
        SELECT td.product_name_snapshot AS product_name,SUM(td.quantity) AS quantity,SUM(td.subtotal) AS revenue,
          CASE WHEN COUNT(td.cost_subtotal)=COUNT(*) THEN SUM(td.cost_subtotal) ELSE NULL END AS cogs,
          CASE WHEN COUNT(td.cost_subtotal)=COUNT(*) THEN SUM(td.subtotal)-SUM(td.cost_subtotal) ELSE NULL END AS gross_profit
        FROM transaction_details td JOIN transactions tx ON tx.id=td.transaction_id
        WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)
        GROUP BY td.product_name_snapshot ORDER BY quantity DESC,revenue DESC LIMIT 5
      ) x),JSON_ARRAY()),
      'batch_profitability',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT(
        'batch_id',x.batch_id,'batch_code',x.batch_code,'product_id',x.product_id,'product_code',x.product_code,'product_name',x.product_name,
        'supplier_id',x.supplier_id,'supplier_code',x.supplier_code,'supplier_name',x.supplier_name,
        'received_at',x.received_at,'expires_on',x.expires_on,'quantity_received',x.quantity_received,'unit_cost',CAST(x.unit_cost AS CHAR),'initial_batch_value',x.initial_batch_value,
        'sold_quantity',x.sold_quantity,'sales_original',x.sales_original,'sales_revenue',x.sales_revenue,'promo_discount',x.promo_discount,
        'sales_cogs',x.sales_cogs,'gross_profit',x.gross_profit,'profit_margin_percent',x.profit_margin_percent,'average_final_unit_price',x.average_final_unit_price,
        'manual_out_quantity',x.manual_out_quantity,'manual_out_cost',x.manual_out_cost,
        'expired_quantity',x.expired_quantity,'expired_cost',x.expired_cost,
        'adjustment_down_quantity',x.adjustment_down_quantity,'adjustment_down_cost',x.adjustment_down_cost,
        'remaining_quantity',x.remaining_quantity,'remaining_value',x.remaining_value
      )) FROM (
        SELECT b.id AS batch_id,b.batch_code,p.id AS product_id,p.product_code,p.name AS product_name,
          b.supplier_id,COALESCE(s.supplier_code,'') AS supplier_code,COALESCE(s.name,'Supplier tidak tercatat') AS supplier_name,
          b.received_at,b.expires_on,b.quantity_received,b.unit_cost,ROUND(b.quantity_received*b.unit_cost,0) AS initial_batch_value,
          COALESCE(sa.sold_quantity,0) AS sold_quantity,COALESCE(sa.sales_original,0) AS sales_original,
          COALESCE(sa.sales_revenue,0) AS sales_revenue,COALESCE(sa.promo_discount,0) AS promo_discount,
          COALESCE(sa.sales_cogs,0) AS sales_cogs,COALESCE(sa.sales_revenue,0)-COALESCE(sa.sales_cogs,0) AS gross_profit,
          CASE WHEN COALESCE(sa.sales_revenue,0)>0 THEN ROUND((COALESCE(sa.sales_revenue,0)-COALESCE(sa.sales_cogs,0))/sa.sales_revenue*100,2) ELSE NULL END AS profit_margin_percent,
          CASE WHEN COALESCE(sa.sold_quantity,0)>0 THEN ROUND(sa.sales_revenue/sa.sold_quantity,2) ELSE NULL END AS average_final_unit_price,
          COALESCE(nx.manual_out_quantity,0) AS manual_out_quantity,COALESCE(nx.manual_out_cost,0) AS manual_out_cost,
          COALESCE(nx.expired_quantity,0) AS expired_quantity,COALESCE(nx.expired_cost,0) AS expired_cost,
          COALESCE(nx.adjustment_down_quantity,0) AS adjustment_down_quantity,COALESCE(nx.adjustment_down_cost,0) AS adjustment_down_cost,
          CASE WHEN b.expires_on IS NOT NULL AND b.expires_on<CURDATE() THEN 0 ELSE b.quantity_remaining END AS remaining_quantity,CASE WHEN b.expires_on IS NOT NULL AND b.expires_on<CURDATE() THEN 0 ELSE ROUND(b.quantity_remaining*b.unit_cost,0) END AS remaining_value
        FROM inventory_batches b JOIN products p ON p.id=b.product_id
        LEFT JOIN suppliers s ON s.id=b.supplier_id
        LEFT JOIN (
          SELECT bd.batch_id,SUM(bd.quantity) AS sold_quantity,
            SUM(bd.quantity*td.original_unit_price) AS sales_original,
            SUM(bd.quantity*td.unit_price) AS sales_revenue,
            SUM(bd.quantity*(td.original_unit_price-td.unit_price)) AS promo_discount,
            SUM(bd.cost_total) AS sales_cogs
          FROM stock_movement_batch_details bd
          JOIN stock_movements sm ON sm.id=bd.movement_id AND sm.movement_type='SALE'
          JOIN transactions tx ON tx.id=sm.transaction_id
          JOIN transaction_details td ON td.transaction_id=tx.id AND td.product_id=sm.product_id
          WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)
          GROUP BY bd.batch_id
        ) sa ON sa.batch_id=b.id
        LEFT JOIN (
          SELECT bd.batch_id,
            SUM(CASE WHEN sm.movement_type='OUT' THEN bd.quantity ELSE 0 END) AS manual_out_quantity,
            SUM(CASE WHEN sm.movement_type='OUT' THEN bd.cost_total ELSE 0 END) AS manual_out_cost,
            SUM(CASE WHEN sm.movement_type='EXPIRED' THEN bd.quantity ELSE 0 END) AS expired_quantity,
            SUM(CASE WHEN sm.movement_type='EXPIRED' THEN bd.cost_total ELSE 0 END) AS expired_cost,
            SUM(CASE WHEN sm.movement_type='ADJUSTMENT' AND sm.stock_after<sm.stock_before THEN bd.quantity ELSE 0 END) AS adjustment_down_quantity,
            SUM(CASE WHEN sm.movement_type='ADJUSTMENT' AND sm.stock_after<sm.stock_before THEN bd.cost_total ELSE 0 END) AS adjustment_down_cost
          FROM stock_movement_batch_details bd JOIN stock_movements sm ON sm.id=bd.movement_id
          WHERE sm.created_at >= '${from} 00:00:00' AND sm.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)
            AND (sm.movement_type IN ('OUT','EXPIRED') OR (sm.movement_type='ADJUSTMENT' AND sm.stock_after<sm.stock_before))
          GROUP BY bd.batch_id
        ) nx ON nx.batch_id=b.id
        WHERE b.quantity_remaining>0
          OR (b.received_at >= '${from} 00:00:00' AND b.received_at < DATE_ADD('${to}',INTERVAL 1 DAY))
          OR COALESCE(sa.sold_quantity,0)>0 OR COALESCE(nx.manual_out_quantity,0)>0
          OR COALESCE(nx.expired_quantity,0)>0 OR COALESCE(nx.adjustment_down_quantity,0)>0
      ) x),JSON_ARRAY()),
      'supplier_receipts',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT(
        'batch_id',x.batch_id,'batch_code',x.batch_code,'supplier_id',x.supplier_id,'supplier_code',x.supplier_code,'supplier_name',x.supplier_name,
        'product_code',x.product_code,'product_name',x.product_name,'received_at',x.received_at,'expires_on',x.expires_on,
        'quantity_received',x.quantity_received,'unit_cost',x.unit_cost,'purchase_value',x.purchase_value,'received_by',x.received_by
      )) FROM (
        SELECT ib.id AS batch_id,ib.batch_code,ib.supplier_id,COALESCE(s.supplier_code,'') AS supplier_code,
          COALESCE(s.name,'Supplier tidak tercatat (batch historis)') AS supplier_name,
          p.product_code,p.name AS product_name,DATE_FORMAT(ib.received_at,'%Y-%m-%d %H:%i:%s') AS received_at,
          ib.expires_on,ib.quantity_received,CAST(ib.unit_cost AS CHAR) AS unit_cost,
          ROUND(ib.quantity_received*ib.unit_cost,0) AS purchase_value,COALESCE(u.username,'—') AS received_by
        FROM inventory_batches ib
        JOIN products p ON p.id=ib.product_id
        LEFT JOIN suppliers s ON s.id=ib.supplier_id
        LEFT JOIN users u ON u.id=ib.received_by
        WHERE ib.supplier_id IS NOT NULL
          AND ib.received_at >= '${from} 00:00:00' AND ib.received_at < DATE_ADD('${to}',INTERVAL 1 DAY)
        ORDER BY ib.received_at DESC,ib.id DESC
      ) x),JSON_ARRAY()),
      'supplier_sales_trace',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT(
        'transaction_id',x.transaction_id,'invoice_number',x.invoice_number,'sold_at',x.sold_at,
        'supplier_id',x.supplier_id,'supplier_code',x.supplier_code,'supplier_name',x.supplier_name,
        'batch_id',x.batch_id,'batch_code',x.batch_code,'product_code',x.product_code,'product_name',x.product_name,
        'quantity',x.quantity,'sales_unit_price',x.sales_unit_price,'allocated_revenue',x.allocated_revenue,
        'unit_cost',x.unit_cost,'allocated_cogs',x.allocated_cogs,'allocated_gross_profit',x.allocated_gross_profit
      )) FROM (
        SELECT tx.id AS transaction_id,tx.invoice_number,DATE_FORMAT(tx.created_at,'%Y-%m-%d %H:%i:%s') AS sold_at,
          ib.supplier_id,COALESCE(s.supplier_code,'') AS supplier_code,
          COALESCE(s.name,'Supplier tidak tercatat (batch historis)') AS supplier_name,
          ib.id AS batch_id,ib.batch_code,p.product_code,p.name AS product_name,bd.quantity,
          td.unit_price AS sales_unit_price,ROUND(td.unit_price*bd.quantity,0) AS allocated_revenue,
          CAST(bd.unit_cost_snapshot AS CHAR) AS unit_cost,bd.cost_total AS allocated_cogs,
          ROUND(td.unit_price*bd.quantity,0)-bd.cost_total AS allocated_gross_profit
        FROM transactions tx
        JOIN stock_movements sm ON sm.transaction_id=tx.id AND sm.movement_type='SALE'
        JOIN stock_movement_batch_details bd ON bd.movement_id=sm.id
        JOIN inventory_batches ib ON ib.id=bd.batch_id
        JOIN products p ON p.id=sm.product_id
        JOIN transaction_details td ON td.transaction_id=tx.id AND td.product_id=sm.product_id
        LEFT JOIN suppliers s ON s.id=ib.supplier_id
        WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY)
        ORDER BY tx.created_at DESC,tx.id DESC,ib.id DESC
      ) x),JSON_ARRAY()),
      'by_day',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('date',x.report_date,'transactions',x.transaction_count,'revenue',x.revenue,'tax',x.tax_amount)) FROM (
        SELECT DATE(tx.created_at) AS report_date,COUNT(*) AS transaction_count,SUM(tx.subtotal) AS revenue,SUM(tx.tax_amount) AS tax_amount
        FROM transactions tx WHERE tx.created_at >= '${from} 00:00:00' AND tx.created_at < DATE_ADD('${to}',INTERVAL 1 DAY) GROUP BY DATE(tx.created_at) ORDER BY DATE(tx.created_at)
      ) x),JSON_ARRAY()),
      'generated_at',DATE_FORMAT(NOW(),'%Y-%m-%d %H:%i:%s')
    );"
    result="$(db_query "$sql")" || { reports__error 'gagal menghitung laporan. Periksa migration v2, tabel batch, dan hak akses database.'; return 2; }
    [[ -n "$result" ]] || { reports__error 'respons laporan dari database kosong.'; return 2; }
    # Derive cross-check totals from per-batch allocations. The UI can then
    # flag a report as incomplete if batch revenue/COGS do not reconcile with
    # the immutable transaction snapshots.
    result="$(jq -c '
      def as_bool: (. == true or . == 1 or . == "1");
      .sales_costing_complete = (.sales_costing_complete | as_bool) |
      .inventory_costing_complete = (.inventory_costing_complete | as_bool) |
      .costing_complete = (.costing_complete | as_bool) |
      .batch_profitability = (.batch_profitability // []) |
      .batch_initial_capital_report_total = ([.batch_profitability[]? | (.initial_batch_value // 0)] | add // 0) |
      .batch_sold_quantity_total = ([.batch_profitability[]? | (.sold_quantity // 0)] | add // 0) |
      .batch_remaining_quantity_total = ([.batch_profitability[]? | (.remaining_quantity // 0)] | add // 0) |
      .batch_remaining_value_total = ([.batch_profitability[]? | (.remaining_value // 0)] | add // 0) |
      .batch_sales_revenue_total = ([.batch_profitability[]? | (.sales_revenue // 0)] | add // 0) |
      .batch_sales_cogs_total = ([.batch_profitability[]? | (.sales_cogs // 0)] | add // 0) |
      .batch_gross_profit_total = ([.batch_profitability[]? | (.gross_profit // 0)] | add // 0) |
      .net_operating_profit = .operating_result |
      .batch_reconciliation_complete = (
        .sales_costing_complete == true and
        .batch_sales_revenue_total == (.revenue // 0) and
        .batch_sales_cogs_total == (.cogs // 0) and
        .batch_gross_profit_total == (.gross_profit // 0)
      )
    ' <<< "$result")" || { reports__error 'gagal memvalidasi rekonsiliasi laba per batch.'; return 2; }
    printf '%s\n' "$result"
}

report_daily() {
    (( $# <= 1 )) || { reports__error 'penggunaan: report_daily [YYYY-MM-DD]'; return 1; }
    local report_date="${1-}" summary
    [[ -n "$report_date" ]] || report_date="$(db_query 'SELECT CURRENT_DATE();')" || return 2
    report_date="$(reports__date "$report_date")" || { reports__error 'tanggal laporan tidak valid.'; return 1; }
    summary="$(reports_summary "$report_date" "$report_date")" || return $?
    jq -c --arg date "$report_date" '. + {date:$date,sales_total:.revenue}' <<< "$summary"
}
