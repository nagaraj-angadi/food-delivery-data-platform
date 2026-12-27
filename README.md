# Food Delivery Data Platform

End-to-end batch pipeline on **AWS S3, Snowflake, dbt and Airflow**, using synthetic data.

Status: in progress. Done so far: data generator, S3 to Snowflake access, raw tables.

## Generate data

```bash
python3 generator/generate.py --date 2026-12-01
python3 -m unittest discover -s tests -v
```

Files are named `<entity>_<YYYYMMDD>_<HHMMSS>.csv`. The time is when the file's
window starts (2 hours for orders, the whole day for master files), so
regenerating a day gives the same names.

The same seed and date always give the same files. Each day also plants known
problems (duplicate rows, a late event, cancellations, a negative amount, an
unknown restaurant) and lists them in `data/_manifest/`.

## Folder structure

```
aws/            IAM and trust policies (placeholders only)
generator/      synthetic data generator
sql/01_setup/   storage integration and stage
sql/02_raw/     raw tables and loading
tests/          unit tests
data/           generated files (not in Git)
```

Files in each `sql/` folder run in number order.
