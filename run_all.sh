#!/usr/bin/env bash
# Запуск всего проекта (Linux / macOS). Перед запуском положите исходный файл в папку data (см. data/README.md).
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p output
python3 python/prepare_data.py
createdb retail 2>/dev/null || true
for f in 01_load_raw 02_profiling 03_clean 04_integrity_checks 05_cohorts 06_analysis; do
    echo "===== $f"
    psql -d retail -v ON_ERROR_STOP=1 -q -f "sql/$f.sql"
done
python3 python/validate_with_pandas.py
python3 python/plots.py
python3 python/summary.py
