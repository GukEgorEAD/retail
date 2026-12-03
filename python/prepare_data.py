"""Готовит исходные данные Online Retail II к загрузке в PostgreSQL.

Принимает любой из двух вариантов исходника, положенный в папку data/:
  * online_retail_II.xlsx  (оригинал с сайта UCI, два листа: 2009-2010 и 2010-2011)
  * online_retail_II.csv   (та же таблица одним CSV, например с Kaggle)
и сохраняет data/sales_raw.csv с едиными названиями столбцов.

Запуск из корня проекта:
    python python/prepare_data.py
"""
from pathlib import Path
import sys

import pandas as pd

DATA = Path(__file__).resolve().parent.parent / "data"
XLSX = DATA / "online_retail_II.xlsx"
CSV = DATA / "online_retail_II.csv"
OUT = DATA / "sales_raw.csv"

RENAME = {
    "Invoice": "invoice", "StockCode": "stock_code", "Description": "description",
    "Quantity": "quantity", "InvoiceDate": "invoice_ts", "Price": "price",
    "Customer ID": "customer_id", "CustomerID": "customer_id", "Country": "country",
}
TEXT = {"Invoice": str, "StockCode": str, "Description": str, "Country": str}

if XLSX.exists():
    print("Читаю Excel, это займёт несколько минут...")
    sheets = pd.read_excel(XLSX, sheet_name=None, dtype=TEXT)  # все листы файла
    df = pd.concat(sheets.values(), ignore_index=True)
elif CSV.exists():
    df = pd.read_csv(CSV, dtype=TEXT, encoding_errors="replace")
else:
    sys.exit(f"Не найден ни {XLSX.name}, ни {CSV.name} в папке data. Смотрите data/README.md")

df = df.rename(columns=RENAME)
missing = set(RENAME.values()) - set(df.columns)
if missing:
    sys.exit(f"В исходнике нет столбцов: {missing}")

df["invoice_ts"] = pd.to_datetime(df["invoice_ts"]).dt.strftime("%Y-%m-%d %H:%M:%S")
# Customer ID в Excel хранится как число (13085.0); перевожу в целое без дробной части
df["customer_id"] = pd.to_numeric(df["customer_id"], errors="coerce").astype("Int64")
df["description"] = df["description"].str.strip()
df["quantity"] = pd.to_numeric(df["quantity"]).astype("int64")
df = df[["invoice", "stock_code", "description", "quantity", "invoice_ts", "price", "customer_id", "country"]]
df.to_csv(OUT, index=False)
print(f"Сохранено {len(df):,} строк в {OUT}".replace(",", " "))
