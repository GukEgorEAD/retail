@echo off
rem Run the whole project on Windows: double-click this file or run it from cmd.
rem Before running: put online_retail_II.xlsx into the data folder.

chcp 65001 > nul
cd /d "%~dp0"
set PGCLIENTENCODING=UTF8
set PATH=C:\Program Files\PostgreSQL\17\bin;%PATH%
set PGUSER=postgres
set /p PGPASSWORD=Password for user postgres:

if not exist output mkdir output
python python\prepare_data.py || goto :error
createdb retail 2> nul

for %%f in (01_load_raw 02_profiling 03_clean 04_integrity_checks 05_cohorts 06_analysis) do (
    echo.
    echo ===== %%f
    psql -d retail -v ON_ERROR_STOP=1 -q -f sql\%%f.sql || goto :error
)

python python\validate_with_pandas.py || goto :error
python python\plots.py || goto :error
python python\summary.py
echo.
echo Done.
pause
exit /b 0

:error
echo.
echo Step failed, see the message above.
pause
exit /b 1
