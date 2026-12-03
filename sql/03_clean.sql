-- 03_clean.sql
-- Очистка по результатам профилинга и раскладка данных на три таблицы:
--   sales      строки покупок после очистки (одна строка = товар в счёте)
--   invoices   один счёт на строку: клиент, время, выручка
--   customers  один клиент на строку: страна, первая покупка
-- Каждый шаг очистки записывается в cleaning_log: сколько строк осталось.

DROP TABLE IF EXISTS cleaning_log, sales, invoices, customers CASCADE;

CREATE TABLE cleaning_log (step_no INT, step TEXT, rows_left BIGINT);

INSERT INTO cleaning_log SELECT 1, 'исходные строки', COUNT(*) FROM raw_sales;

-- Шаг 1. Убираю отмены (C...) и бухгалтерские корректировки (A...): это не покупки.
CREATE TEMP TABLE s1 AS
SELECT * FROM raw_sales WHERE invoice !~ '^[CA]';
INSERT INTO cleaning_log SELECT 2, 'без отмен и корректировок', COUNT(*) FROM s1;

-- Шаг 2. Убираю строки без клиента: их нельзя отнести к когорте.
CREATE TEMP TABLE s2 AS
SELECT * FROM s1 WHERE customer_id IS NOT NULL;
INSERT INTO cleaning_log SELECT 3, 'с известным клиентом', COUNT(*) FROM s2;

-- Шаг 3. Убираю нулевые и отрицательные количества и цены.
CREATE TEMP TABLE s3 AS
SELECT * FROM s2 WHERE quantity > 0 AND price > 0;
INSERT INTO cleaning_log SELECT 4, 'количество и цена больше нуля', COUNT(*) FROM s3;

-- Шаг 4. Убираю служебные коды (почтовые расходы, комиссии, ручные правки): оставляю коды из пяти цифр.
CREATE TEMP TABLE s4 AS
SELECT * FROM s3 WHERE stock_code ~ '^[0-9]{5}';
INSERT INTO cleaning_log SELECT 5, 'только товары', COUNT(*) FROM s4;

-- Шаг 5. Убираю полные дубликаты строк.
CREATE TABLE sales AS
SELECT DISTINCT invoice, stock_code, description, quantity, invoice_ts, price, customer_id, country
FROM s4;
INSERT INTO cleaning_log SELECT 6, 'без полных дубликатов', COUNT(*) FROM sales;

ALTER TABLE sales ADD COLUMN line_revenue NUMERIC(12, 2);
UPDATE sales SET line_revenue = quantity * price;

-- Клиенты. У 13 клиентов встречается больше одной страны: беру самую частую (row_number по убыванию числа строк).
CREATE TABLE customers AS
WITH by_country AS (
    SELECT customer_id, country, COUNT(*) AS n,
           ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY COUNT(*) DESC, country) AS rn
    FROM sales
    GROUP BY customer_id, country
)
SELECT b.customer_id,
       b.country,
       f.first_purchase_ts,
       DATE_TRUNC('month', f.first_purchase_ts)::DATE AS cohort_month
FROM by_country b
JOIN (SELECT customer_id, MIN(invoice_ts) AS first_purchase_ts FROM sales GROUP BY customer_id) f
  ON f.customer_id = b.customer_id
WHERE b.rn = 1;
ALTER TABLE customers ADD PRIMARY KEY (customer_id);

-- Счета.
CREATE TABLE invoices AS
SELECT invoice,
       MIN(customer_id)          AS customer_id,
       MIN(invoice_ts)           AS invoice_ts,
       COUNT(*)                  AS n_lines,
       SUM(quantity)             AS n_items,
       SUM(line_revenue)         AS revenue
FROM sales
GROUP BY invoice;
ALTER TABLE invoices ADD PRIMARY KEY (invoice);
ALTER TABLE invoices ADD FOREIGN KEY (customer_id) REFERENCES customers (customer_id);
CREATE INDEX ix_invoices_customer ON invoices (customer_id, invoice_ts);

ANALYZE sales; ANALYZE invoices; ANALYZE customers;

SELECT * FROM cleaning_log ORDER BY step_no;

SELECT 'sales' AS table_name, COUNT(*) AS rows FROM sales
UNION ALL SELECT 'invoices', COUNT(*) FROM invoices
UNION ALL SELECT 'customers', COUNT(*) FROM customers;

\copy (SELECT * FROM cleaning_log ORDER BY step_no) TO 'output/cleaning_log.csv' WITH (FORMAT csv, HEADER true)
