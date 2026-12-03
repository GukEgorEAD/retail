-- 06_analysis.sql
-- Выводы для README: удержание в среднем по когортам, роль повторных клиентов,
-- время до второй покупки, накопленная выручка на клиента, структура по месяцам и странам.

-- 1. Помесячная картина: выручка, активные клиенты, из них новые и вернувшиеся.
DROP TABLE IF EXISTS a_monthly;
CREATE TABLE a_monthly AS
SELECT DATE_TRUNC('month', i.invoice_ts)::DATE                                    AS month,
       SUM(i.revenue)                                                            AS revenue,
       COUNT(DISTINCT i.customer_id)                                             AS active_customers,
       COUNT(DISTINCT i.customer_id) FILTER (WHERE c.cohort_month = DATE_TRUNC('month', i.invoice_ts))  AS new_customers,
       COUNT(DISTINCT i.customer_id) FILTER (WHERE c.cohort_month < DATE_TRUNC('month', i.invoice_ts))  AS returning_customers,
       ROUND(100.0 * SUM(i.revenue) FILTER (WHERE c.cohort_month < DATE_TRUNC('month', i.invoice_ts))
             / SUM(i.revenue), 1)                                                AS returning_revenue_pct
FROM invoices i
JOIN customers c ON c.customer_id = i.customer_id
WHERE i.invoice_ts < DATE '2011-12-01'
GROUP BY 1
ORDER BY 1;

-- 2. Среднее удержание по месяцам жизни, взвешенное по размеру когорт.
--    Беру только когорты, которые успели дожить до этого месяца, и без когорты декабря 2009.
DROP TABLE IF EXISTS a_avg_retention;
CREATE TABLE a_avg_retention AS
WITH sizes AS (
    SELECT cohort_month, cohort_size FROM cohort_retention WHERE month_number = 0
),
grid AS (
    SELECT s.cohort_month, s.cohort_size, g.month_number
    FROM sizes s
    CROSS JOIN generate_series(1, 23) AS g(month_number)
    WHERE s.cohort_month > DATE '2009-12-01'
      AND s.cohort_month + (g.month_number || ' month')::INTERVAL <= DATE '2011-11-01'
)
SELECT g.month_number,
       COUNT(*)                                   AS cohorts_observed,
       SUM(g.cohort_size)                         AS customers_observed,
       SUM(COALESCE(r.active_customers, 0))       AS active_customers,
       ROUND(100.0 * SUM(COALESCE(r.active_customers, 0)) / SUM(g.cohort_size), 1) AS retention_pct
FROM grid g
LEFT JOIN cohort_retention r
       ON r.cohort_month = g.cohort_month AND r.month_number = g.month_number
GROUP BY g.month_number
ORDER BY g.month_number;

-- 3. Когорта декабря 2009 года против всех остальных: насколько она «старше».
DROP TABLE IF EXISTS a_first_cohort_vs_rest;
CREATE TABLE a_first_cohort_vs_rest AS
SELECT 'декабрь 2009' AS cohort_group, month_number, retention_pct
FROM cohort_retention
WHERE cohort_month = DATE '2009-12-01' AND month_number IN (1, 3, 6, 12)
UNION ALL
SELECT 'остальные (среднее)', month_number, retention_pct
FROM a_avg_retention
WHERE month_number IN (1, 3, 6, 12)
ORDER BY cohort_group, month_number;

-- 4. Повторные покупатели: доля клиентов с двумя и более счетами и их доля в выручке.
DROP TABLE IF EXISTS a_repeat;
CREATE TABLE a_repeat AS
WITH per_customer AS (
    SELECT customer_id, COUNT(*) AS n_invoices, SUM(revenue) AS revenue
    FROM invoices
    GROUP BY customer_id
)
SELECT COUNT(*)                                                          AS customers,
       COUNT(*) FILTER (WHERE n_invoices >= 2)                           AS repeat_customers,
       ROUND(100.0 * COUNT(*) FILTER (WHERE n_invoices >= 2) / COUNT(*), 1) AS repeat_customers_pct,
       ROUND(100.0 * SUM(revenue) FILTER (WHERE n_invoices >= 2) / SUM(revenue), 1) AS repeat_revenue_pct,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY n_invoices)           AS median_invoices
FROM per_customer;

-- 5. Через сколько дней клиенты делают вторую покупку (ROW_NUMBER нумерует счета клиента по времени).
DROP TABLE IF EXISTS a_second_purchase;
CREATE TABLE a_second_purchase AS
WITH numbered AS (
    SELECT customer_id, invoice_ts,
           ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY invoice_ts, invoice) AS rn
    FROM invoices
),
gaps AS (
    SELECT n2.customer_id,
           EXTRACT(EPOCH FROM n2.invoice_ts - n1.invoice_ts) / 86400 AS days_to_second
    FROM numbered n1
    JOIN numbered n2 ON n2.customer_id = n1.customer_id AND n1.rn = 1 AND n2.rn = 2
)
SELECT COUNT(*)                                                                       AS customers_with_second,
       ROUND(PERCENTILE_CONT(0.5)  WITHIN GROUP (ORDER BY days_to_second)::NUMERIC, 0) AS median_days,
       ROUND(PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY days_to_second)::NUMERIC, 0) AS p25_days,
       ROUND(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY days_to_second)::NUMERIC, 0) AS p75_days,
       ROUND(100.0 * COUNT(*) FILTER (WHERE days_to_second <= 90) / COUNT(*), 1)        AS within_90_days_pct
FROM gaps;

-- 6. Накопленная выручка на одного клиента через 3, 6 и 12 месяцев, в среднем по когортам 2010 года.
DROP TABLE IF EXISTS a_ltv;
CREATE TABLE a_ltv AS
SELECT month_number,
       ROUND(AVG(cum_revenue_per_customer), 0) AS avg_cum_revenue_per_customer,
       COUNT(*) AS cohorts
FROM cohort_revenue
WHERE cohort_month BETWEEN DATE '2010-01-01' AND DATE '2010-11-01'
  AND month_number IN (0, 3, 6, 12)
GROUP BY month_number
ORDER BY month_number;

-- 7. Страны: клиенты и выручка.
DROP TABLE IF EXISTS a_countries;
CREATE TABLE a_countries AS
SELECT c.country,
       COUNT(DISTINCT c.customer_id)                           AS customers,
       SUM(i.revenue)                                          AS revenue,
       ROUND(100.0 * SUM(i.revenue) / SUM(SUM(i.revenue)) OVER (), 1) AS revenue_pct
FROM customers c
JOIN invoices i ON i.customer_id = c.customer_id
GROUP BY c.country
ORDER BY revenue DESC;

SELECT * FROM a_monthly;
SELECT * FROM a_avg_retention WHERE month_number IN (1, 2, 3, 6, 9, 12, 18);
SELECT * FROM a_first_cohort_vs_rest;
SELECT * FROM a_repeat;
SELECT * FROM a_second_purchase;
SELECT * FROM a_ltv;
SELECT * FROM a_countries LIMIT 5;

\copy a_monthly              TO 'output/monthly.csv'              WITH (FORMAT csv, HEADER true)
\copy a_avg_retention        TO 'output/avg_retention.csv'        WITH (FORMAT csv, HEADER true)
\copy a_first_cohort_vs_rest TO 'output/first_cohort_vs_rest.csv' WITH (FORMAT csv, HEADER true)
\copy a_repeat               TO 'output/repeat.csv'               WITH (FORMAT csv, HEADER true)
\copy a_second_purchase      TO 'output/second_purchase.csv'      WITH (FORMAT csv, HEADER true)
\copy a_ltv                  TO 'output/ltv.csv'                  WITH (FORMAT csv, HEADER true)
\copy a_countries            TO 'output/countries.csv'            WITH (FORMAT csv, HEADER true)
