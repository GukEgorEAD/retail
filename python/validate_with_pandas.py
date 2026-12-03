"""Независимая сверка результатов PostgreSQL с расчётом в pandas.

Скрипт заново читает data/sales_raw.csv, повторяет ту же очистку и сам строит когорты,
а затем сравнивает свои числа с выгрузками из папки output/.

Запуск из корня проекта:
    python python/validate_with_pandas.py
"""
from pathlib import Path
import sys

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "output"
failures = []
checks_done = []


def check(name, expected, actual, tol=0.0):
    ok = abs(float(expected) - float(actual)) <= tol
    checks_done.append(name)
    print(f"{'OK  ' if ok else 'FAIL'} {name}: postgres={expected} pandas={actual}")
    if not ok:
        failures.append(name)


df = pd.read_csv(ROOT / "data" / "sales_raw.csv", dtype={"invoice": str, "stock_code": str, "description": str},
                 keep_default_na=True, parse_dates=["invoice_ts"])

# 1. Та же очистка, что в 03_clean.sql, с подсчётом строк на каждом шаге
log = pd.read_csv(OUT / "cleaning_log.csv").set_index("step_no")["rows_left"]
steps = [len(df)]
df = df[~df["invoice"].str.match(r"^[CA]")]; steps.append(len(df))
df = df[df["customer_id"].notna()]; steps.append(len(df))
df = df[(df["quantity"] > 0) & (df["price"] > 0)]; steps.append(len(df))
df = df[df["stock_code"].str.match(r"^[0-9]{5}")]; steps.append(len(df))
df = df.drop_duplicates(subset=["invoice", "stock_code", "description", "quantity", "invoice_ts", "price",
                                "customer_id", "country"]); steps.append(len(df))
print("== cleaning_log.csv")
for i, n in enumerate(steps, start=1):
    check(f"шаг очистки {i}", log[i], n)

df["customer_id"] = df["customer_id"].astype(int)
df["revenue"] = (df["quantity"] * df["price"]).round(2)

# 2. Когорты: месяц первой покупки и удержание по месяцам жизни (активность до 30.11.2011)
first = df.groupby("customer_id")["invoice_ts"].min().dt.to_period("M")
act = df[df["invoice_ts"] < "2011-12-01"].copy()
act["month"] = act["invoice_ts"].dt.to_period("M")
act = act[["customer_id", "month"]].drop_duplicates()
act["cohort"] = act["customer_id"].map(first)
act["month_number"] = (act["month"] - act["cohort"]).apply(lambda x: x.n)
mine = act.groupby(["cohort", "month_number"]).size().rename("active").reset_index()
sizes = first[first < pd.Period("2011-12", "M")].value_counts().rename("size")
mine["size"] = mine["cohort"].map(sizes)

pg = pd.read_csv(OUT / "cohort_retention.csv")
pg["cohort"] = pd.to_datetime(pg["cohort_month"]).dt.to_period("M")
m = pg.merge(mine, on=["cohort", "month_number"], how="outer", indicator=True)
print("\n== cohort_retention.csv")
check("ячеек матрицы только в одном из расчётов", 0, (m["_merge"] != "both").sum())
check("ячеек с разным числом активных клиентов", 0, (m["active_customers"] != m["active"]).sum())
check("ячеек с разным размером когорты", 0, (m["cohort_size"] != m["size"]).sum())

# 3. Повторные покупатели и выручка
print("\n== repeat.csv")
rep = pd.read_csv(OUT / "repeat.csv").iloc[0]
per = df.groupby("customer_id").agg(n_invoices=("invoice", "nunique"), revenue=("revenue", "sum"))
check("клиентов", rep["customers"], len(per))
check("повторных клиентов", rep["repeat_customers"], (per["n_invoices"] >= 2).sum())
check("доля выручки повторных, %", rep["repeat_revenue_pct"],
      round(100 * per.loc[per["n_invoices"] >= 2, "revenue"].sum() / per["revenue"].sum(), 1), tol=0.05)

print("\n== monthly.csv")
mon = pd.read_csv(OUT / "monthly.csv")
mon_pd = df[df["invoice_ts"] < "2011-12-01"].groupby(df["invoice_ts"].dt.to_period("M"))["revenue"].sum()
check("суммарная выручка до декабря 2011", round(mon["revenue"].sum(), 2), round(mon_pd.sum(), 2), tol=0.05)

print()
if failures:
    print(f"Расхождений: {len(failures)} из {len(checks_done)}")
    sys.exit(1)
print(f"Все проверки совпали: {len(checks_done)} из {len(checks_done)}.")
