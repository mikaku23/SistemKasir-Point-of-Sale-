-- MINI POS v5.0: supplier master data and supplier traceability for stock receipts.
-- Prefer bin/upgrade-db-v5.sh --apply for an existing database: it backs up and handles partial states.
-- This SQL is the reference migration for a clean, verified pre-v5 schema; run only once.
-- The migration is additive and preserves all existing batches.
USE mini_pos;

CREATE TABLE IF NOT EXISTS suppliers (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    supplier_code VARCHAR(40) NOT NULL,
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

ALTER TABLE inventory_batches
    ADD COLUMN supplier_id BIGINT UNSIGNED NULL AFTER received_by,
    ADD KEY idx_inventory_batches_supplier (supplier_id, received_at),
    ADD CONSTRAINT fk_inventory_batches_supplier FOREIGN KEY (supplier_id) REFERENCES suppliers(id)
      ON UPDATE CASCADE ON DELETE RESTRICT;

-- Historical batches are intentionally left with supplier_id = NULL.
-- Do not guess suppliers for receipts made before this feature.
