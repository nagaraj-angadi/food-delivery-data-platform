# Food Delivery Data Platform

End-to-end batch pipeline on **AWS S3, Snowflake, dbt and Airflow**, using synthetic data.

Status: in progress. Done so far: data generator.

## Generate data

```bash
python3 generator/generate.py --date 2026-12-01
python3 -m unittest discover -s tests -v
```

The same seed and date always give the same files. Each day also plants known
problems (duplicate rows, a late event, cancellations, a negative amount, an
unknown restaurant) and lists them in `data/_manifest/`.
