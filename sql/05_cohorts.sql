-- 05_cohorts.sql
-- Когорты по месяцу первой покупки и матрица удержания.
--
-- Два решения, которые влияют на цифры:
--   * Декабрь 2011 года в данных неполный (до 9 числа), поэтому активность считаю до 30 ноября 2011.
--   * Когорта декабря 2009 года собирает всех, кто был клиентом и раньше (данные начинаются с 1 декабря 2009),
--     поэтому в средних по когортам я её не учитываю, а показываю отдельно.

DROP TABLE IF EXISTS cohort_retention, cohort_revenue;

-- Удержание: доля клиентов когорты, сделавших хотя бы одну покупку через N месяцев после первой.
CREATE TABLE cohort_retention AS
WITH activity AS (
    SELECT DISTINCT i.customer_id,
           DATE_TRUNC('month', i.invoice_ts)::DATE AS activity_month
    FROM invoices i
    WHERE i.invoice_ts < DATE '2011-12-01'
),
cohort_size AS (
    SELECT cohort_month, COUNT(*) AS cohort_size
    FROM customers
    WHERE cohort_month < DATE '2011-12-01'
    GROUP BY cohort_month
),
counts AS (
    SELECT c.cohort_month,
           (EXTRACT(YEAR FROM a.activity_month) - EXTRACT(YEAR FROM c.cohort_month)) * 12
             + EXTRACT(MONTH FROM a.activity_month) - EXTRACT(MONTH FROM c.cohort_month) AS month_number,
           COUNT(*) AS active_customers
    FROM activity a
    JOIN customers c ON c.customer_id = a.customer_id
    GROUP BY 1, 2
)
SELECT k.cohort_month,
       s.cohort_size,
       k.month_number::INT AS month_number,
       k.active_customers,
       ROUND(100.0 * k.active_customers / s.cohort_size, 1) AS retention_pct
FROM counts k
JOIN cohort_size s ON s.cohort_month = k.cohort_month
ORDER BY k.cohort_month, k.month_number;

-- Выручка когорты по месяцам жизни и накопленная выручка на одного клиента (через SUM OVER).
CREATE TABLE cohort_revenue AS
WITH rev AS (
    SELECT c.cohort_month,
           ((EXTRACT(YEAR FROM i.invoice_ts) - EXTRACT(YEAR FROM c.cohort_month)) * 12
             + EXTRACT(MONTH FROM i.invoice_ts) - EXTRACT(MONTH FROM c.cohort_month))::INT AS month_number,
           SUM(i.revenue) AS revenue
    FROM invoices i
    JOIN customers c ON c.customer_id = i.customer_id
    WHERE i.invoice_ts < DATE '2011-12-01'
    GROUP BY 1, 2
)
SELECT r.cohort_month,
       r.month_number,
       r.revenue,
       ROUND(SUM(r.revenue) OVER (PARTITION BY r.cohort_month ORDER BY r.month_number)
             / s.cohort_size, 2) AS cum_revenue_per_customer
FROM rev r
JOIN (SELECT cohort_month, COUNT(*) AS cohort_size FROM customers GROUP BY cohort_month) s
  ON s.cohort_month = r.cohort_month
ORDER BY r.cohort_month, r.month_number;

-- Проверка: в месяце 0 удержание каждой когорты равно 100%.
SELECT COUNT(*) AS cohorts,
       COUNT(*) FILTER (WHERE retention_pct = 100) AS cohorts_with_100_in_month_0
FROM cohort_retention
WHERE month_number = 0;

-- Матрица удержания для первых 12 месяцев (строки = когорты, столбцы = месяцы жизни).
SELECT cohort_month, cohort_size,
       MAX(retention_pct) FILTER (WHERE month_number = 1)  AS m1,
       MAX(retention_pct) FILTER (WHERE month_number = 2)  AS m2,
       MAX(retention_pct) FILTER (WHERE month_number = 3)  AS m3,
       MAX(retention_pct) FILTER (WHERE month_number = 6)  AS m6,
       MAX(retention_pct) FILTER (WHERE month_number = 12) AS m12
FROM cohort_retention
GROUP BY cohort_month, cohort_size
ORDER BY cohort_month;

\copy cohort_retention TO 'output/cohort_retention.csv' WITH (FORMAT csv, HEADER true)
\copy cohort_revenue   TO 'output/cohort_revenue.csv'   WITH (FORMAT csv, HEADER true)
