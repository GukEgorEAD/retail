"""Печатает ключевые числа для README по выгрузкам из output/.

Запуск из корня проекта:
    python python/summary.py
"""
from pathlib import Path

import pandas as pd

OUT = Path(__file__).resolve().parent.parent / "output"


def fmt(n):
    return f"{int(round(n)):,}".replace(",", " ")


log = pd.read_csv(OUT / "cleaning_log.csv").set_index("step_no")["rows_left"]
avg = pd.read_csv(OUT / "avg_retention.csv").set_index("month_number")["retention_pct"]
vs = pd.read_csv(OUT / "first_cohort_vs_rest.csv")
rep = pd.read_csv(OUT / "repeat.csv").iloc[0]
sec = pd.read_csv(OUT / "second_purchase.csv").iloc[0]
ltv = pd.read_csv(OUT / "ltv.csv").set_index("month_number")["avg_cum_revenue_per_customer"]
mon = pd.read_csv(OUT / "monthly.csv")
cty = pd.read_csv(OUT / "countries.csv")

print(f"Строк исходно: {fmt(log[1])}, после очистки: {fmt(log[6])} ({100 * log[6] / log[1]:.1f}%)")
print(f"  отмены и корректировки: {fmt(log[1] - log[2])}, без клиента: {fmt(log[2] - log[3])}, "
      f"нулевые количества и цены: {fmt(log[3] - log[4])}, служебные коды: {fmt(log[4] - log[5])}, "
      f"дубликаты: {fmt(log[5] - log[6])}")
print(f"Клиентов: {fmt(rep['customers'])}")
print(f"Удержание новых когорт: месяц 1 {avg[1]}%, месяц 3 {avg[3]}%, месяц 6 {avg[6]}%, месяц 12 {avg[12]}%")
d = vs[vs["cohort_group"] == "декабрь 2009"].set_index("month_number")["retention_pct"]
print(f"Когорта декабря 2009: месяц 1 {d[1]}%, месяц 3 {d[3]}%, месяц 12 {d[12]}%")
print(f"Повторных клиентов (2 и больше счетов): {rep['repeat_customers_pct']}%, их доля в выручке {rep['repeat_revenue_pct']}%")
print(f"Вторая покупка: медиана {sec['median_days']:.0f} дней (25% быстрее {sec['p25_days']:.0f}, 25% дольше {sec['p75_days']:.0f}), "
      f"в течение 90 дней {sec['within_90_days_pct']}%")
print(f"Накопленная выручка на клиента (когорты 2010): сразу £{ltv[0]:.0f}, за 3 мес. £{ltv[3]:.0f}, "
      f"за 6 мес. £{ltv[6]:.0f}, за 12 мес. £{ltv[12]:.0f} (в {ltv[12] / ltv[0]:.1f} раза больше первой покупки)")
ret = mon[mon["month"] >= "2011-01-01"]
print(f"В 2011 году вернувшиеся клиенты дали {ret['returning_revenue_pct'].min()}...{ret['returning_revenue_pct'].max()}% выручки месяца")
peak = mon.loc[mon["revenue"].idxmax()]
print(f"Пик выручки: {peak['month'][:7]}, £{fmt(peak['revenue'])}")
print(f"Великобритания: {cty.iloc[0]['revenue_pct']}% выручки")
