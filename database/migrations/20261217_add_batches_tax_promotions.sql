-- MINI POS v2 migration: FEFO inventory batches, batch cost history, PPN and promos.
-- BACK UP mini_pos FIRST. Run this file ONCE on an existing v1 database.
-- Do not run after importing the updated database/schema.sql into a fresh DB.
USE mini_pos;

CREATE TABLE IF NOT EXISTS tax_settings (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    tax_name VARCHAR(40) NOT NULL DEFAULT 'PPN',
    tax_percent DECIMAL(5,2) UNSIGNED NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id), KEY idx_tax_settings_active (is_active,id),
    CONSTRAINT chk_tax_settings_percent CHECK (tax_percent <= 100.00)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS product_promotions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    product_id BIGINT UNSIGNED NOT NULL,
    discount_percent DECIMAL(5,2) UNSIGNED NOT NULL,
    starts_at DATETIME NOT NULL,
    ends_at DATETIME NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id), KEY idx_promotions_product_window (product_id,is_active,starts_at,ends_at),
    CONSTRAINT fk_promotions_product FOREIGN KEY (product_id) REFERENCES products(id)
      ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_promotions_percent CHECK (discount_percent > 0 AND discount_percent <= 100),
    CONSTRAINT chk_promotions_dates CHECK (ends_at > starts_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS inventory_batches (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    product_id BIGINT UNSIGNED NOT NULL,
    received_by BIGINT UNSIGNED NOT NULL,
    quantity_received INT UNSIGNED NOT NULL,
    quantity_remaining INT UNSIGNED NOT NULL,
    unit_cost DECIMAL(26,6) UNSIGNED NOT NULL,
    expires_on DATE NULL COMMENT 'NULL means non-perishable; otherwise last valid date',
    received_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    notes VARCHAR(255) NULL,
    PRIMARY KEY (id), KEY idx_inventory_batches_fefo (product_id,expires_on,received_at,id),
    KEY idx_inventory_batches_expiry (expires_on,quantity_remaining),
    CONSTRAINT fk_inventory_batches_product FOREIGN KEY (product_id) REFERENCES products(id)
      ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_inventory_batches_user FOREIGN KEY (received_by) REFERENCES users(id)
      ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_inventory_batches_quantity CHECK (quantity_received > 0 AND quantity_remaining <= quantity_received)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS stock_movement_batch_details (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    movement_id BIGINT UNSIGNED NOT NULL,
    batch_id BIGINT UNSIGNED NOT NULL,
    quantity INT UNSIGNED NOT NULL,
    unit_cost_snapshot DECIMAL(26,6) UNSIGNED NOT NULL,
    cost_total BIGINT UNSIGNED NOT NULL,
    PRIMARY KEY (id), KEY idx_movement_batch_detail_batch (batch_id),
    CONSTRAINT fk_movement_batch_detail_movement FOREIGN KEY (movement_id) REFERENCES stock_movements(id)
      ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_movement_batch_detail_batch FOREIGN KEY (batch_id) REFERENCES inventory_batches(id)
      ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_movement_batch_detail_quantity CHECK (quantity > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE stock_movements
    MODIFY movement_type ENUM('IN','OUT','ADJUSTMENT','SALE','EXPIRED') NOT NULL;

ALTER TABLE transactions
    ADD COLUMN subtotal BIGINT UNSIGNED NOT NULL DEFAULT 0 AFTER user_id,
    ADD COLUMN discount_total BIGINT UNSIGNED NOT NULL DEFAULT 0 AFTER subtotal,
    ADD COLUMN tax_setting_id BIGINT UNSIGNED NULL AFTER discount_total,
    ADD COLUMN tax_percent_snapshot DECIMAL(5,2) UNSIGNED NOT NULL DEFAULT 0 AFTER tax_setting_id,
    ADD COLUMN tax_amount BIGINT UNSIGNED NOT NULL DEFAULT 0 AFTER tax_percent_snapshot,
    ADD CONSTRAINT fk_transactions_tax_setting FOREIGN KEY (tax_setting_id) REFERENCES tax_settings(id)
      ON UPDATE CASCADE ON DELETE SET NULL;

UPDATE transactions SET subtotal=total WHERE subtotal=0 AND total>0;

ALTER TABLE transaction_details
    ADD COLUMN original_unit_price BIGINT UNSIGNED NOT NULL DEFAULT 0 AFTER unit_price,
    ADD COLUMN promo_id BIGINT UNSIGNED NULL AFTER original_unit_price,
    ADD COLUMN promo_percent_snapshot DECIMAL(5,2) UNSIGNED NOT NULL DEFAULT 0 AFTER promo_id,
    ADD COLUMN discount_subtotal BIGINT UNSIGNED NOT NULL DEFAULT 0 AFTER promo_percent_snapshot,
    ADD CONSTRAINT fk_transaction_details_promo FOREIGN KEY (promo_id) REFERENCES product_promotions(id)
      ON UPDATE CASCADE ON DELETE SET NULL;

UPDATE transaction_details SET original_unit_price=unit_price WHERE original_unit_price=0;

-- Existing positive stock cannot be assigned an expiry date or batch cost by guessing.
-- Review the result. Reconcile it explicitly in Inventory before enabling sales.
SELECT id,product_code,name,stock,average_cost
FROM products WHERE stock>0 ORDER BY id;
