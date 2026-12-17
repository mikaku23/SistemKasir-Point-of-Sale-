-- MINI POS v6 development seed data.
-- Codes are generated from each inserted row ID; no manual code is supplied.
-- Seed rows are only inserted when the product name does not already exist.
-- No default Admin credentials are inserted here.

USE mini_pos;

INSERT INTO products (product_code, name, price, stock, min_stock, is_active)
SELECT CONCAT('TMP-SEED-', REPLACE(UUID(), '-', '')), seed.name, seed.price, 0, seed.min_stock, 1
FROM (SELECT 'Indomie Goreng' AS name, 3500 AS price, 5 AS min_stock
      UNION ALL SELECT 'Air Mineral 600ml', 4000, 5
      UNION ALL SELECT 'Roti Cokelat', 5000, 3
      UNION ALL SELECT 'Kopi Sachet', 2000, 5
      UNION ALL SELECT 'Susu UHT 250ml', 6000, 3) AS seed
WHERE NOT EXISTS (SELECT 1 FROM products p WHERE p.name = seed.name);

UPDATE products
SET product_code = CONCAT('BRG-', DATE_FORMAT(created_at, '%y'), '-',
  CASE WHEN CHAR_LENGTH(CAST(id AS CHAR)) < 3 THEN LPAD(CAST(id AS CHAR), 3, '0') ELSE CAST(id AS CHAR) END)
WHERE product_code LIKE 'TMP-SEED-%';
