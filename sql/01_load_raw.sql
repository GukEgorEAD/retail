-- 01_load_raw.sql
-- Загрузка подготовленного файла data/sales_raw.csv (его делает python/prepare_data.py).
-- Запуск из корня проекта: psql -d retail -f sql/01_load_raw.sql

DROP TABLE IF EXISTS raw_sales CASCADE;

CREATE TABLE raw_sales (
    invoice     TEXT,           -- номер счёта; если начинается с C, это отмена
    stock_code  TEXT,           -- код товара
    description TEXT,
    quantity    INT,
    invoice_ts  TIMESTAMP,
    price       NUMERIC,        -- цена за единицу, фунты (без округления: встречаются цены вроде 0.001)
    customer_id INT,            -- бывает пустым
    country     TEXT
);

\copy raw_sales FROM 'data/sales_raw.csv' WITH (FORMAT csv, HEADER true)

-- Для оригинальных данных должно получиться 1 067 371 строка.
SELECT COUNT(*) AS rows_loaded FROM raw_sales;
