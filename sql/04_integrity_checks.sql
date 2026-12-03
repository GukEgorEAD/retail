-- 04_integrity_checks.sql
-- Проверки, что при очистке и агрегации ничего не потерялось и не размножилось.
-- Если хотя бы одна не прошла, скрипт падает с ошибкой.

DROP TABLE IF EXISTS integrity_checks;
CREATE TABLE integrity_checks (check_no INT, check_name TEXT, expected NUMERIC, actual NUMERIC, ok BOOLEAN);

INSERT INTO integrity_checks (check_no, check_name, expected, actual)
-- 1. Выручка по счетам равна выручке по строкам.
SELECT 1, 'выручка: счета = строки', (SELECT SUM(line_revenue) FROM sales), (SELECT SUM(revenue) FROM invoices)
UNION ALL
-- 2. Число строк в счетах равно числу строк продаж.
SELECT 2, 'строки: счета = продажи', (SELECT COUNT(*) FROM sales), (SELECT SUM(n_lines) FROM invoices)
UNION ALL
-- 3. У каждого счёта ровно один клиент (0 счетов с несколькими клиентами).
SELECT 3, 'счетов с несколькими клиентами', 0,
       (SELECT COUNT(*) FROM (SELECT invoice FROM sales GROUP BY invoice HAVING COUNT(DISTINCT customer_id) > 1) x)
UNION ALL
-- 4. JOIN счетов с клиентами не теряет и не размножает строки.
SELECT 4, 'счета после JOIN с customers', (SELECT COUNT(*) FROM invoices),
       (SELECT COUNT(*) FROM invoices i JOIN customers c ON c.customer_id = i.customer_id)
UNION ALL
-- 5. Клиентов столько же, сколько разных customer_id в продажах.
SELECT 5, 'число клиентов', (SELECT COUNT(DISTINCT customer_id) FROM sales), (SELECT COUNT(*) FROM customers)
UNION ALL
-- 6. В продажах после очистки нет пропусков и неположительных значений.
SELECT 6, 'плохих строк в sales', 0,
       (SELECT COUNT(*) FROM sales WHERE customer_id IS NULL OR quantity <= 0 OR price <= 0 OR invoice ~ '^[CA]')
UNION ALL
-- 7. Первая покупка клиента совпадает с его самым ранним счётом.
SELECT 7, 'клиентов с неверной первой покупкой', 0,
       (SELECT COUNT(*) FROM customers c
        WHERE c.first_purchase_ts <> (SELECT MIN(invoice_ts) FROM invoices i WHERE i.customer_id = c.customer_id));

UPDATE integrity_checks SET ok = (expected = actual);
SELECT * FROM integrity_checks ORDER BY check_no;

DO $$
DECLARE failed INT;
BEGIN
    SELECT COUNT(*) INTO failed FROM integrity_checks WHERE NOT ok;
    IF failed > 0 THEN
        RAISE EXCEPTION 'Не прошли проверки: %. Смотри таблицу integrity_checks.', failed;
    END IF;
END $$;
