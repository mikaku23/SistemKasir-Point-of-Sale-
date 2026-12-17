#!/bin/bash
# Haliq — dashboard summary. Read-only; metrics are computed by MariaDB.
[[ "${_MINI_POS_DASHBOARD_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_DASHBOARD_LOADED=1

dashboard_summary() {
    local sales_costing_complete_sql inventory_costing_complete_sql sql result
    declare -F db_query >/dev/null 2>&1 || { printf 'dashboard: db_query() belum tersedia.\n' >&2; return 1; }

    # A sale with no detail rows is treated as incomplete rather than zero-HPP.
    sales_costing_complete_sql="NOT EXISTS (
      SELECT 1 FROM transactions t
      WHERE DATE(t.created_at)=CURRENT_DATE()
        AND NOT EXISTS (SELECT 1 FROM transaction_details d WHERE d.transaction_id=t.id)
    ) AND NOT EXISTS (
      SELECT 1 FROM transaction_details d
      INNER JOIN transactions t ON t.id=d.transaction_id
      WHERE DATE(t.created_at)=CURRENT_DATE() AND d.cost_subtotal IS NULL
    )"

    # SALE is already represented in transaction_details HPP; only non-sale
    # stock reductions are evaluated here so they are not double-counted.
    inventory_costing_complete_sql="NOT EXISTS (
      SELECT 1 FROM stock_movements sm
      WHERE DATE(sm.created_at)=CURRENT_DATE()
        AND (sm.movement_type='OUT' OR (sm.movement_type='ADJUSTMENT' AND sm.stock_after < sm.stock_before))
        AND sm.cost_total IS NULL
    )"

    sql="SELECT JSON_OBJECT(
      'active_products', (SELECT COUNT(*) FROM products WHERE is_active=1),
      'transactions_today', (SELECT COUNT(*) FROM transactions WHERE DATE(created_at)=CURRENT_DATE()),
      'sales_today', (SELECT COALESCE(SUM(total),0) FROM transactions WHERE DATE(created_at)=CURRENT_DATE()),
      'low_stock_products', (SELECT COUNT(*) FROM products WHERE is_active=1 AND stock <= min_stock),
      'sales_costing_complete_today', (${sales_costing_complete_sql}),
      'inventory_costing_complete_today', (${inventory_costing_complete_sql}),
      'costing_complete_today', ((${sales_costing_complete_sql}) AND (${inventory_costing_complete_sql})),
      'cogs_today', CASE WHEN (${sales_costing_complete_sql}) THEN (
        SELECT COALESCE(SUM(d.cost_subtotal),0)
        FROM transactions t
        INNER JOIN transaction_details d ON d.transaction_id=t.id
        WHERE DATE(t.created_at)=CURRENT_DATE()
      ) ELSE NULL END,
      'gross_profit_today', CASE WHEN (${sales_costing_complete_sql}) THEN (
        (SELECT COALESCE(SUM(total),0) FROM transactions WHERE DATE(created_at)=CURRENT_DATE())
        -
        (SELECT COALESCE(SUM(d.cost_subtotal),0)
         FROM transactions t INNER JOIN transaction_details d ON d.transaction_id=t.id
         WHERE DATE(t.created_at)=CURRENT_DATE())
      ) ELSE NULL END,
      'operating_expenses_today', (
        SELECT COALESCE(SUM(amount),0) FROM operating_expenses
        WHERE expense_date=CURRENT_DATE() AND is_voided=0
      ),
      'inventory_losses_today', CASE WHEN (${inventory_costing_complete_sql}) THEN (
        SELECT COALESCE(SUM(cost_total),0) FROM stock_movements
        WHERE DATE(created_at)=CURRENT_DATE()
          AND (movement_type='OUT' OR (movement_type='ADJUSTMENT' AND stock_after < stock_before))
      ) ELSE NULL END,
      'net_operating_profit_today', CASE WHEN ((${sales_costing_complete_sql}) AND (${inventory_costing_complete_sql})) THEN (
        (SELECT COALESCE(SUM(total),0) FROM transactions WHERE DATE(created_at)=CURRENT_DATE())
        -
        (SELECT COALESCE(SUM(d.cost_subtotal),0)
         FROM transactions t INNER JOIN transaction_details d ON d.transaction_id=t.id
         WHERE DATE(t.created_at)=CURRENT_DATE())
        -
        (SELECT COALESCE(SUM(amount),0) FROM operating_expenses
         WHERE expense_date=CURRENT_DATE() AND is_voided=0)
        -
        (SELECT COALESCE(SUM(cost_total),0) FROM stock_movements
         WHERE DATE(created_at)=CURRENT_DATE()
           AND (movement_type='OUT' OR (movement_type='ADJUSTMENT' AND stock_after < stock_before)))
      ) ELSE NULL END,
      'generated_at', DATE_FORMAT(NOW(), '%Y-%m-%d %H:%i:%s')
    );"

    result="$(db_query "$sql")" || { printf 'dashboard: gagal mengambil ringkasan. Pastikan migration costing telah diterapkan.\n' >&2; return 2; }
    [[ -n "$result" ]] || { printf 'dashboard: respons database kosong.\n' >&2; return 2; }
    printf '%s\n' "$result"
}
