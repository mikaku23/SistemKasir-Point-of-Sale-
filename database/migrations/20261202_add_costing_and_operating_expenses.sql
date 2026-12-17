-- MINI POS migration: inventory costing + operating expenses.
-- RUN ONCE after taking a backup. This migration is intentionally additive.
-- Do not rerun it: MySQL 8.0 does not provide a portable ADD COLUMN IF NOT EXISTS
-- syntax across the supported MySQL/MariaDB range.
-- Existing transaction detail / movement cost snapshots remain NULL because
-- historical cost cannot be reconstructed safely from today's product data.

USE mini_pos;

ALTER TABLE products
    ADD COLUMN average_cost DECIMAL(26,6) UNSIGNED NULL DEFAULT NULL
        COMMENT 'Moving weighted-average cost per unit; NULL means not valued'
        AFTER min_stock;

ALTER TABLE transaction_details
    ADD COLUMN unit_cost_snapshot DECIMAL(26,6) UNSIGNED NULL DEFAULT NULL AFTER unit_price,
    ADD COLUMN cost_subtotal BIGINT UNSIGNED NULL DEFAULT NULL AFTER subtotal,
    ADD CONSTRAINT chk_transaction_details_cost_snapshot CHECK (
        (unit_cost_snapshot IS NULL AND cost_subtotal IS NULL)
        OR (unit_cost_snapshot IS NOT NULL AND cost_subtotal IS NOT NULL
            AND cost_subtotal = ROUND(unit_cost_snapshot * quantity, 0))
    );

ALTER TABLE stock_movements
    ADD COLUMN unit_cost_snapshot DECIMAL(26,6) UNSIGNED NULL DEFAULT NULL AFTER quantity,
    ADD COLUMN cost_total BIGINT UNSIGNED NULL DEFAULT NULL AFTER unit_cost_snapshot,
    ADD CONSTRAINT chk_stock_movements_cost_snapshot CHECK (
        (unit_cost_snapshot IS NULL AND cost_total IS NULL)
        OR (unit_cost_snapshot IS NOT NULL AND cost_total IS NOT NULL
            AND cost_total = ROUND(unit_cost_snapshot * quantity, 0))
    );

CREATE TABLE IF NOT EXISTS operating_expenses (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    expense_date DATE NOT NULL,
    category VARCHAR(60) NOT NULL,
    description VARCHAR(255) NOT NULL,
    amount BIGINT UNSIGNED NOT NULL COMMENT 'Whole IDR amount',
    created_by BIGINT UNSIGNED NOT NULL,
    is_voided TINYINT(1) NOT NULL DEFAULT 0,
    voided_at DATETIME NULL DEFAULT NULL,
    voided_by BIGINT UNSIGNED NULL DEFAULT NULL,
    void_reason VARCHAR(255) NULL DEFAULT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_operating_expenses_date (expense_date, is_voided),
    KEY idx_operating_expenses_created_by (created_by, created_at),
    CONSTRAINT fk_operating_expenses_created_by
        FOREIGN KEY (created_by) REFERENCES users (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_operating_expenses_voided_by
        FOREIGN KEY (voided_by) REFERENCES users (id)
        ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT chk_operating_expenses_amount CHECK (amount > 0),
    -- MySQL does not allow CHECK constraints to reference columns that
    -- participate in FK referential actions. voided_by is therefore
    -- validated by the application layer while its FK validates user existence.
    CONSTRAINT chk_operating_expenses_void_state CHECK (
        (is_voided = 0 AND voided_at IS NULL AND void_reason IS NULL)
        OR
        (is_voided = 1 AND voided_at IS NOT NULL AND void_reason IS NOT NULL)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Reconciliation query after migration:
-- Products with stock > 0 and average_cost IS NULL must be valued before sale.
SELECT id, product_code, name, stock, average_cost
FROM products
WHERE stock > 0 AND average_cost IS NULL
ORDER BY id;
