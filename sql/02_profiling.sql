-- 02_profiling.sql
-- Разведка качества данных: по каждому запросу принимается решение об очистке в 03_clean.sql.

-- 1. Период, число строк, счетов, клиентов, стран.
SELECT MIN(invoice_ts)              AS first_ts,
       MAX(invoice_ts)              AS last_ts,
       COUNT(*)                     AS rows,
       COUNT(DISTINCT invoice)      AS invoices,
       COUNT(DISTINCT customer_id)  AS customers,
       COUNT(DISTINCT country)      AS countries
FROM raw_sales;

-- 2. Строки без клиента: их нельзя отнести к когорте.
SELECT COUNT(*) FILTER (WHERE customer_id IS NULL) AS rows_without_customer,
       ROUND(100.0 * COUNT(*) FILTER (WHERE customer_id IS NULL) / COUNT(*), 1) AS pct
FROM raw_sales;

-- 3. Отмены (счёт начинается с C), отрицательные количества, нулевые и отрицательные цены.
SELECT COUNT(*) FILTER (WHERE invoice LIKE 'C%') AS cancellation_rows,
       COUNT(*) FILTER (WHERE invoice LIKE 'A%') AS adjustment_rows,
       COUNT(*) FILTER (WHERE quantity <= 0)     AS non_positive_quantity,
       COUNT(*) FILTER (WHERE price <= 0)        AS non_positive_price
FROM raw_sales;

-- 4. Полные дубликаты строк.
SELECT SUM(n - 1) AS duplicate_rows
FROM (
    SELECT COUNT(*) AS n
    FROM raw_sales
    GROUP BY invoice, stock_code, description, quantity, invoice_ts, price, customer_id, country
    HAVING COUNT(*) > 1
) d;

-- 5. Служебные коды вместо товаров: почтовые расходы, скидки, комиссии и т. п.
--    У настоящих товаров код начинается с пяти цифр.
SELECT stock_code, MIN(description) AS example_description, COUNT(*) AS rows
FROM raw_sales
WHERE stock_code !~ '^[0-9]{5}'
GROUP BY stock_code
ORDER BY rows DESC
LIMIT 15;

-- 6. Один ли у счёта клиент и одна ли страна?
SELECT COUNT(*) FILTER (WHERE n_customers > 1) AS invoices_with_several_customers,
       COUNT(*) FILTER (WHERE n_countries > 1) AS invoices_with_several_countries
FROM (
    SELECT invoice, COUNT(DISTINCT customer_id) AS n_customers, COUNT(DISTINCT country) AS n_countries
    FROM raw_sales
    GROUP BY invoice
) i;

-- 7. Один ли у клиента всегда одна и та же страна?
SELECT COUNT(*) AS customers_with_several_countries
FROM (
    SELECT customer_id
    FROM raw_sales
    WHERE customer_id IS NOT NULL
    GROUP BY customer_id
    HAVING COUNT(DISTINCT country) > 1
) c;
