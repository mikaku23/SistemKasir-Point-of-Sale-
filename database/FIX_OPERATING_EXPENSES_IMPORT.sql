-- MINI POS: fix operating_expenses CHECK/FK incompatibility.
-- Use this only if schema.sql already created the other tables but stopped
-- while creating operating_expenses. If the table already exists, do not run.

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
    CONSTRAINT chk_operating_expenses_void_state CHECK (
        (is_voided = 0 AND voided_at IS NULL AND void_reason IS NULL)
        OR
        (is_voided = 1 AND voided_at IS NOT NULL AND void_reason IS NOT NULL)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Note: the application must also enforce:
-- is_voided=0 => voided_by IS NULL
-- is_voided=1 => voided_by IS NOT NULL and the referenced user must exist.
-- The FK enforces existence when voided_by is non-NULL.
