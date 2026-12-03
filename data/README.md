# Данные

Положите сюда **один** из двух файлов:

* `online_retail_II.xlsx` с сайта UCI: https://archive.ics.uci.edu/dataset/502/online+retail+ii (кнопка Download, внутри архива файл `online_retail_II.xlsx`, два листа: 2009-2010 и 2010-2011);
* или `online_retail_II.csv` с Kaggle (та же таблица одним файлом).

Скрипт `python/prepare_data.py` сам поймёт, какой файл лежит, и сделает из него `sales_raw.csv` для загрузки в PostgreSQL. Должна получиться 1 067 371 строка.

Сами файлы в репозиторий не загружены: они большие и есть в открытом доступе.
