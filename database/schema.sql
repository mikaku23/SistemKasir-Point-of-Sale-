-- MINI POS database schema
-- MySQL 8.0.16+ or MariaDB 10.5+ (JSON_ARRAYAGG) / InnoDB / utf8mb4
-- Currency fields are stored as whole Indonesian Rupiah (no decimal fraction).

CREATE DATABASE IF NOT EXISTS mini_pos
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE mini_pos;

-- 1. Single Admin account. The application setup creates the first account.
-- Do not insert a default plaintext password here.
CREATE TABLE IF NOT EXISTS users (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    username VARCHAR(50) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_users_username (username)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;


-- 2. Supplier master data. Suppliers are soft-deleted to preserve receipt history.
CREATE TABLE IF NOT EXISTS suppliers (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    supplier_code VARCHAR(40) NOT NULL COMMENT 'Generated: SUP-YY-ID (minimum 3 digits)',
    name VARCHAR(120) NOT NULL,
    contact_person VARCHAR(100) NULL,
    phone VARCHAR(40) NULL,
    email VARCHAR(120) NULL,
    address VARCHAR(255) NULL,
    notes VARCHAR(255) NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_suppliers_code (supplier_code),
    KEY idx_suppliers_name (name),
    KEY idx_suppliers_active (is_active, name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. Product master data. Stock starts at zero and is changed through Inventory
-- or successful Sales operations, not through the Products edit form.
CREATE TABLE IF NOT EXISTS products (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    product_code VARCHAR(40) NOT NULL COMMENT 'Generated: BRG-YY-ID (minimum 3 digits)',
    name VARCHAR(120) NOT NULL,
    price BIGINT UNSIGNED NOT NULL DEFAULT 0 COMMENT 'Whole IDR amount',
    stock INT UNSIGNED NOT NULL DEFAULT 0,
    min_stock INT UNSIGNED NOT NULL DEFAULT 0,
    average_cost DECIMAL(26,6) UNSIGNED NULL DEFAULT NULL COMMENT 'Moving weighted-average cost per unit; NULL means not valued',
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_products_product_code (product_code),
    KEY idx_products_name (name),
    KEY idx_products_active_stock (is_active, stock, min_stock)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. A completed cash sale. A row is inserted only as part of a successful,
-- atomic sale operation. Transactions are historical records and are not deleted.
CREATE TABLE IF NOT EXISTS transactions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    invoice_number VARCHAR(40) NOT NULL COMMENT 'Generated: INV-YYMMDD-TXNID-RRR',
    checkout_token CHAR(36) NOT NULL COMMENT 'Unique server-generated checkout verification token',
    user_id BIGINT UNSIGNED NOT NULL,
    total BIGINT UNSIGNED NOT NULL,
    paid BIGINT UNSIGNED NOT NULL,
    change_amount BIGINT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_transactions_invoice_number (invoice_number),
    UNIQUE KEY uq_transactions_checkout_token (checkout_token),
    KEY idx_transactions_created_at (created_at),
    KEY idx_transactions_user_created (user_id, created_at),
    CONSTRAINT fk_transactions_user
        FOREIGN KEY (user_id) REFERENCES users (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_transactions_paid CHECK (paid >= total),
    CONSTRAINT chk_transactions_change CHECK (change_amount = paid - total)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 4. Immutable snapshots of the products sold at the time of each transaction.
CREATE TABLE IF NOT EXISTS transaction_details (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    transaction_id BIGINT UNSIGNED NOT NULL,
    product_id BIGINT UNSIGNED NOT NULL,
    product_code_snapshot VARCHAR(40) NOT NULL,
    product_name_snapshot VARCHAR(120) NOT NULL,
    unit_price BIGINT UNSIGNED NOT NULL,
    unit_cost_snapshot DECIMAL(26,6) UNSIGNED NULL DEFAULT NULL,
    quantity INT UNSIGNED NOT NULL,
    subtotal BIGINT UNSIGNED NOT NULL,
    cost_subtotal BIGINT UNSIGNED NULL DEFAULT NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_transaction_product (transaction_id, product_id),
    KEY idx_transaction_details_product (product_id),
    CONSTRAINT fk_transaction_details_transaction
        FOREIGN KEY (transaction_id) REFERENCES transactions (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_transaction_details_product
        FOREIGN KEY (product_id) REFERENCES products (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_transaction_details_quantity CHECK (quantity > 0),
    CONSTRAINT chk_transaction_details_subtotal CHECK (subtotal = unit_price * quantity),
    CONSTRAINT chk_transaction_details_cost_snapshot CHECK (
        (unit_cost_snapshot IS NULL AND cost_subtotal IS NULL)
        OR (unit_cost_snapshot IS NOT NULL AND cost_subtotal IS NOT NULL
            AND cost_subtotal = ROUND(unit_cost_snapshot * quantity, 0))
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 5. Audit trail for every stock change: receipt, manual issue, adjustment, or sale.
-- quantity is always a positive absolute amount; stock_before/stock_after show direction.
CREATE TABLE IF NOT EXISTS stock_movements (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    product_id BIGINT UNSIGNED NOT NULL,
    user_id BIGINT UNSIGNED NOT NULL,
    transaction_id BIGINT UNSIGNED NULL,
    movement_type ENUM('IN', 'OUT', 'ADJUSTMENT', 'SALE') NOT NULL,
    quantity INT UNSIGNED NOT NULL,
    unit_cost_snapshot DECIMAL(26,6) UNSIGNED NULL DEFAULT NULL,
    cost_total BIGINT UNSIGNED NULL DEFAULT NULL,
    stock_before INT UNSIGNED NOT NULL,
    stock_after INT UNSIGNED NOT NULL,
    notes VARCHAR(255) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_stock_movements_product_created (product_id, created_at),
    KEY idx_stock_movements_transaction (transaction_id),
    KEY idx_stock_movements_user_created (user_id, created_at),
    CONSTRAINT fk_stock_movements_product
        FOREIGN KEY (product_id) REFERENCES products (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_stock_movements_user
        FOREIGN KEY (user_id) REFERENCES users (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_stock_movements_transaction
        FOREIGN KEY (transaction_id) REFERENCES transactions (id)
        ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT chk_stock_movements_quantity CHECK (quantity > 0),
    CONSTRAINT chk_stock_movements_cost_snapshot CHECK (
        (unit_cost_snapshot IS NULL AND cost_total IS NULL)
        OR (unit_cost_snapshot IS NOT NULL AND cost_total IS NOT NULL
            AND cost_total = ROUND(unit_cost_snapshot * quantity, 0))
    ),
    CONSTRAINT chk_stock_movements_sale_transaction CHECK (
        (movement_type = 'SALE' AND transaction_id IS NOT NULL)
        OR (movement_type <> 'SALE' AND transaction_id IS NULL)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;


-- 6. Operating expenses are separate from sales. Expenses are append-only;
-- corrections should be recorded by voiding the original and adding a new row.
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

-- 7. Tax settings are versioned; completed sales keep immutable tax snapshots.
CREATE TABLE IF NOT EXISTS tax_settings (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    tax_name VARCHAR(40) NOT NULL DEFAULT 'PPN',
    tax_percent DECIMAL(5,2) UNSIGNED NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_tax_settings_active (is_active, id),
    CONSTRAINT chk_tax_settings_percent CHECK (tax_percent <= 100.00)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 8. Product promotions are historical; active price is derived from the
-- current time window. Expired/disabled promos never overwrite products.price.
CREATE TABLE IF NOT EXISTS product_promotions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    product_id BIGINT UNSIGNED NOT NULL,
    discount_percent DECIMAL(5,2) UNSIGNED NOT NULL,
    starts_at DATETIME NOT NULL,
    ends_at DATETIME NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_promotions_product_window (product_id, is_active, starts_at, ends_at),
    CONSTRAINT fk_promotions_product FOREIGN KEY (product_id) REFERENCES products (id)
      ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_promotions_percent CHECK (discount_percent > 0 AND discount_percent <= 100),
    CONSTRAINT chk_promotions_dates CHECK (ends_at > starts_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 9. Inventory is tracked by receipt batches. FEFO (earliest expiry first)
-- allocates physical stock; cost snapshots always come from the consumed batch.
CREATE TABLE IF NOT EXISTS inventory_batches (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    batch_code VARCHAR(80) NOT NULL COMMENT 'Generated: BATCH-ID-PRODUCT-SUPPLIER-YYMMDD',
    product_id BIGINT UNSIGNED NOT NULL,
    received_by BIGINT UNSIGNED NOT NULL,
    supplier_id BIGINT UNSIGNED NULL COMMENT 'NULL only for opening valuation or non-purchase stock adjustment',
    quantity_received INT UNSIGNED NOT NULL,
    quantity_remaining INT UNSIGNED NOT NULL,
    unit_cost DECIMAL(26,6) UNSIGNED NOT NULL,
    expires_on DATE NULL COMMENT 'NULL means non-perishable; otherwise last valid date',
    received_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    notes VARCHAR(255) NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_inventory_batches_batch_code (batch_code),
    KEY idx_inventory_batches_fefo (product_id, expires_on, received_at, id),
    KEY idx_inventory_batches_expiry (expires_on, quantity_remaining),
    KEY idx_inventory_batches_supplier (supplier_id, received_at),
    CONSTRAINT fk_inventory_batches_supplier FOREIGN KEY (supplier_id) REFERENCES suppliers (id)
      ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_inventory_batches_product FOREIGN KEY (product_id) REFERENCES products (id)
      ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_inventory_batches_user FOREIGN KEY (received_by) REFERENCES users (id)
      ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_inventory_batches_quantity CHECK (quantity_received > 0 AND quantity_remaining <= quantity_received)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 10. Exact batch allocations for OUT, SALE, ADJUSTMENT and EXPIRED movements.
CREATE TABLE IF NOT EXISTS stock_movement_batch_details (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    movement_id BIGINT UNSIGNED NOT NULL,
    batch_id BIGINT UNSIGNED NOT NULL,
    quantity INT UNSIGNED NOT NULL,
    unit_cost_snapshot DECIMAL(26,6) UNSIGNED NOT NULL,
    cost_total BIGINT UNSIGNED NOT NULL,
    PRIMARY KEY (id),
    KEY idx_movement_batch_detail_batch (batch_id),
    CONSTRAINT fk_movement_batch_detail_movement FOREIGN KEY (movement_id) REFERENCES stock_movements (id)
      ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_movement_batch_detail_batch FOREIGN KEY (batch_id) REFERENCES inventory_batches (id)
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
    ADD CONSTRAINT fk_transactions_tax_setting FOREIGN KEY (tax_setting_id) REFERENCES tax_settings (id)
      ON UPDATE CASCADE ON DELETE SET NULL;

UPDATE transactions SET subtotal=total WHERE subtotal=0 AND total>0;

ALTER TABLE transaction_details
    ADD COLUMN original_unit_price BIGINT UNSIGNED NOT NULL DEFAULT 0 AFTER unit_price,
    ADD COLUMN promo_id BIGINT UNSIGNED NULL AFTER original_unit_price,
    ADD COLUMN promo_percent_snapshot DECIMAL(5,2) UNSIGNED NOT NULL DEFAULT 0 AFTER promo_id,
    ADD COLUMN discount_subtotal BIGINT UNSIGNED NOT NULL DEFAULT 0 AFTER promo_percent_snapshot,
    ADD CONSTRAINT fk_transaction_details_promo FOREIGN KEY (promo_id) REFERENCES product_promotions (id)
      ON UPDATE CASCADE ON DELETE SET NULL;

UPDATE transaction_details SET original_unit_price=unit_price WHERE original_unit_price=0;
