"""Графики для README по выгрузкам из папки output/.

Запуск из корня проекта:
    python python/plots.py
"""
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import LinearSegmentedColormap
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "output"
FIG = ROOT / "figures"
FIG.mkdir(exist_ok=True)

BLUE, ORANGE, GRAY = "#2a78d6", "#eb6834", "#9a9893"
INK, MUTED, SURFACE = "#0b0b0b", "#52514e", "#fcfcfb"
plt.rcParams.update({
    "figure.facecolor": SURFACE, "axes.facecolor": SURFACE, "axes.edgecolor": "#d8d7d2",
    "axes.labelcolor": MUTED, "xtick.color": MUTED, "ytick.color": MUTED, "text.color": INK,
    "axes.grid": True, "grid.color": "#ecebe7", "grid.linewidth": 0.8, "axes.axisbelow": True,
    "axes.spines.top": False, "axes.spines.right": False, "font.size": 10, "savefig.dpi": 150,
})


def finish(fig, ax, title, subtitle, name):
    ax.set_title(title, loc="left", fontsize=12, fontweight="bold", pad=22)
    ax.text(0, 1.02, subtitle, transform=ax.transAxes, fontsize=9, color=MUTED)
    fig.tight_layout()
    fig.savefig(FIG / name, bbox_inches="tight")
    plt.close(fig)


# 1. Тепловая карта удержания: когорты x месяцы жизни (первые 12 месяцев)
r = pd.read_csv(OUT / "cohort_retention.csv")
r = r[r["month_number"].between(1, 12)]
mat = r.pivot(index="cohort_month", columns="month_number", values="retention_pct").sort_index()
sizes = pd.read_csv(OUT / "cohort_retention.csv").query("month_number == 0").set_index("cohort_month")["cohort_size"]
fig, ax = plt.subplots(figsize=(11, 8.5))
cmap = LinearSegmentedColormap.from_list("blues", ["#eef4fc", "#2a78d6", "#123d73"])
vals = mat.values
im = ax.imshow(vals, cmap=cmap, aspect="auto", vmin=0, vmax=45)
for i in range(vals.shape[0]):
    for j in range(vals.shape[1]):
        if not np.isnan(vals[i, j]):
            ax.text(j, i, f"{vals[i, j]:.0f}", ha="center", va="center", fontsize=8,
                    color="white" if vals[i, j] > 25 else INK)
ax.set_xticks(range(vals.shape[1]))
ax.set_xticklabels(mat.columns)
ax.set_yticks(range(vals.shape[0]))
ax.set_yticklabels([f"{m[:7]}  ({sizes[m]})" for m in mat.index], fontsize=8)
ax.set_xlabel("месяц после первой покупки")
ax.grid(False)
cb = fig.colorbar(im, ax=ax, fraction=0.03, pad=0.02)
cb.set_label("удержание, %", color=MUTED)
finish(fig, ax, "Удержание клиентов по когортам, %",
       "строка = месяц первой покупки (в скобках размер когорты); активность до 30.11.2011",
       "retention_heatmap.png")

# 2. Средняя кривая удержания (взвешенная, без когорты декабря 2009) и отдельно когорта декабря 2009
avg = pd.read_csv(OUT / "avg_retention.csv")
full = pd.read_csv(OUT / "cohort_retention.csv")
dec = full[(full["cohort_month"] == "2009-12-01") & (full["month_number"].between(1, 23))]
fig, ax = plt.subplots(figsize=(9, 4.2))
ax.plot(avg["month_number"], avg["retention_pct"], color=BLUE, lw=2, marker="o", ms=4)
ax.plot(dec["month_number"], dec["retention_pct"], color=GRAY, lw=2, ls="--")
ax.text(avg["month_number"].iloc[-1] + 0.3, avg["retention_pct"].iloc[-1], "новые когорты\n(взвешенное среднее)",
        color=BLUE, fontsize=8, va="center")
ax.text(dec["month_number"].iloc[-1] + 0.3, dec["retention_pct"].iloc[-1], "когорта декабря 2009", color=MUTED,
        fontsize=8, va="center")
ax.set_xlim(0.5, 27)
ax.set_ylim(0, 50)
ax.set_xlabel("месяц после первой покупки")
ax.set_ylabel("удержание, %")
finish(fig, ax, "Кривая удержания", "доля клиентов когорты, купивших хотя бы раз в этом месяце", "retention_curve.png")

# 3. Активные клиенты по месяцам: новые и вернувшиеся (вместе = все активные)
mon = pd.read_csv(OUT / "monthly.csv")
x = np.arange(len(mon))
fig, ax = plt.subplots(figsize=(11, 4.2))
ax.bar(x, mon["returning_customers"], color=BLUE, width=0.8, label="вернувшиеся")
ax.bar(x, mon["new_customers"], bottom=mon["returning_customers"], color=ORANGE, width=0.8, label="новые")
ax.set_xticks(x[::2])
ax.set_xticklabels([m[:7] for m in mon["month"]][::2], rotation=45, ha="right", fontsize=8)
ax.set_ylabel("активных клиентов")
ax.grid(axis="x", visible=False)
ax.legend(frameon=False, loc="upper left", fontsize=8)
finish(fig, ax, "Активные клиенты по месяцам", "декабрь 2009: все клиенты считаются новыми, потому что данные начинаются с этого месяца",
       "active_customers.png")

# 4. Накопленная выручка на клиента по когортам 2010 года
rev = pd.read_csv(OUT / "cohort_revenue.csv")
rev = rev[rev["cohort_month"].between("2010-01-01", "2010-11-01") & (rev["month_number"] <= 12)]
fig, ax = plt.subplots(figsize=(9, 4.2))
for cm, g in rev.groupby("cohort_month"):
    ax.plot(g["month_number"], g["cum_revenue_per_customer"], color=BLUE, alpha=0.25, lw=1)
mean = rev.groupby("month_number")["cum_revenue_per_customer"].mean()
ax.plot(mean.index, mean.values, color=BLUE, lw=2.5)
ax.text(12.2, mean.iloc[-1], f"среднее\n£{mean.iloc[-1]:,.0f}".replace(",", " "), color=BLUE, fontsize=8, va="center")
ax.set_xlim(0, 13.5)
ax.set_xlabel("месяц после первой покупки")
ax.set_ylabel("накопленная выручка на клиента, £")
finish(fig, ax, "Сколько приносит клиент со временем", "когорты января ... ноября 2010; тонкие линии = отдельные когорты",
       "cumulative_revenue.png")

print("Графики сохранены в", FIG)
