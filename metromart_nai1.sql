-- 1. SETUP AND RAW TABLES

CREATE DATABASE IF NOT EXISTS metromart_nairobi;
USE metromart_nairobi;

CREATE TABLE branches_raw (
    branch_id INT,
    branch_name VARCHAR(50),
    area VARCHAR(50)
);

CREATE TABLE products_raw (
    product_id INT,
    product_name VARCHAR(100),
    category VARCHAR(50)
);

CREATE TABLE product_price_history_raw (
    price_id INT,
    product_id INT,
    effective_date DATE,
    unit_cost_kes DECIMAL(10, 2),
    selling_price_kes DECIMAL(10, 2)
);

CREATE TABLE customers_raw (
    customer_id VARCHAR(20),
    signup_date DATE,
    home_branch_id INT,
    area_raw VARCHAR(50)
);

CREATE TABLE transactions_raw (
    transaction_id VARCHAR(20),
    sale_date DATE,
    branch_id INT,
    customer_id VARCHAR(20),
    payment_method VARCHAR(30)
);

CREATE TABLE transaction_items_raw (
    line_id INT,
    transaction_id VARCHAR(20),
    product_id INT,
    quantity INT,
    unit_price_kes DECIMAL(10, 2)
);

-- Load the 6 CSV files from metromart_data/ into the raw tables above before running the cleaning steps below.

-- 2. CREATE STAGING TABLES

CREATE TABLE branches_staging1 LIKE branches_raw;
INSERT INTO branches_staging1 SELECT * FROM branches_raw;

CREATE TABLE products_staging1 LIKE products_raw;
INSERT INTO products_staging1 SELECT * FROM products_raw;

CREATE TABLE product_price_history_staging1 LIKE product_price_history_raw;
INSERT INTO product_price_history_staging1 SELECT * FROM product_price_history_raw;

CREATE TABLE customers_staging1 LIKE customers_raw;
INSERT INTO customers_staging1 SELECT * FROM customers_raw;

CREATE TABLE transactions_staging1 LIKE transactions_raw;
INSERT INTO transactions_staging1 SELECT * FROM transactions_raw;

CREATE TABLE transaction_items_staging1 LIKE transaction_items_raw;
INSERT INTO transaction_items_staging1 SELECT * FROM transaction_items_raw;

-- 3. REMOVE DUPLICATES AND INVALID ROWS

DROP TABLE IF EXISTS transactions_staging2;

CREATE TABLE transactions_staging2 AS
WITH ranked_transactions AS (
    SELECT
        transaction_id,
        sale_date,
        branch_id,
        customer_id,
        payment_method,
        ROW_NUMBER() OVER (PARTITION BY transaction_id ORDER BY transaction_id) AS row_num
    FROM transactions_staging1
)
SELECT
    transaction_id,
    sale_date,
    branch_id,
    customer_id,
    payment_method
FROM ranked_transactions
WHERE row_num = 1;

DROP TABLE IF EXISTS transaction_items_staging2;

CREATE TABLE transaction_items_staging2 AS
WITH ranked_items AS (
    SELECT
        line_id,
        transaction_id,
        product_id,
        quantity,
        unit_price_kes,
        ROW_NUMBER() OVER (PARTITION BY line_id ORDER BY line_id) AS row_num
    FROM transaction_items_staging1
)
SELECT
    line_id,
    transaction_id,
    product_id,
    quantity,
    unit_price_kes
FROM ranked_items
WHERE row_num = 1
  AND quantity > 0;

-- 4. STANDARDIZE DATA AND HANDLE BLANKS

-- Standardize M-PESA spellings
UPDATE transactions_staging2
SET payment_method = 'M-PESA'
WHERE LOWER(TRIM(payment_method)) IN ('mpesa', 'm-pesa');

-- Convert blank customer IDs to NULL (walk-in shoppers)
UPDATE transactions_staging2
SET customer_id = NULL
WHERE TRIM(customer_id) = '';

-- Trim spaces and fix casing for customer areas
UPDATE customers_staging1
SET area_raw = CASE LOWER(TRIM(area_raw))
    WHEN 'cbd' THEN 'CBD'
    WHEN 'thika road' THEN 'Thika Road'
    WHEN 'westlands' THEN 'Westlands'
    WHEN 'kilimani' THEN 'Kilimani'
    WHEN 'ruaka' THEN 'Ruaka'
    WHEN 'kasarani' THEN 'Kasarani'
    WHEN 'embakasi' THEN 'Embakasi'
    WHEN 'rongai' THEN 'Rongai'
    ELSE TRIM(area_raw)
END;

ALTER TABLE customers_staging1
RENAME COLUMN area_raw TO area;