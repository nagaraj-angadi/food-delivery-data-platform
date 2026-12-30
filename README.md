# Food Delivery Data Platform

End-to-end batch pipeline on **AWS S3, Snowflake, dbt and Airflow**, using synthetic data.

Three days of data have run end to end (S3, Snowpipe, raw, dbt), the third
through the Airflow DAGs. A bad file test (`scripts/bad_file_test.py`) confirms
that a file Snowflake cannot read goes to `error/` and is logged as `FAILED`.

## Flow

```mermaid
flowchart LR
    G[Python generator] --> I[S3 incoming/]
    I -->|Snowpipe: orders, items<br>COPY: masters| R[(RAW)]
    R --> S[(STAGING<br>typed, de-duplicated)]
    S --> H[(SNAPSHOTS<br>SCD2)]
    S --> M[(MARTS<br>star schema)]
    H --> M
    I -->|loaded and verified| A[S3 archive/<br>30 days]
    I -->|did not load| E[S3 error/]
    R --> L[(AUDIT<br>run log)]
```

Airflow runs each step: order files every 2 hours, master files daily.

![Airflow orders DAG with all runs green](docs/images/airflow_orders_dag.png)

## Documentation

1. [Requirements](docs/01_requirements.md)
2. [Architecture and design decisions](docs/02_architecture.md)
3. [Data model](docs/03_data_model.md)
4. [Running and verifying](docs/04_run_and_verify.md)

## History (SCD)

| Dimension | Type 2 (new version) | Type 1 (overwritten) |
|---|---|---|
| dim_customer | address | name, city |
| dim_restaurant | rating, commission | name, city, cuisine |
| dim_menu_item | price | item name |
| dim_rider | zone | name |

Each has a surrogate key, `valid_from`, `valid_to` (9999-12-31 while current),
`curr_ind` and `scd_version`. Facts join to the version valid at order time.

## Generate data

```bash
python3 generator/generate.py --date 2026-12-01
python3 -m unittest discover -s tests -v
```

From 3 Dec the number of orders changes every day and is higher on weekends
(`--orders` fixes it).

Files are named `<entity>_<YYYYMMDD>_<HHMMSS>.csv`. The time is when the file's
window starts (2 hours for orders, the whole day for master files), so
regenerating a day gives the same names.

The same seed and date always give the same files. Each day also plants known
problems (duplicate rows, a late event, cancellations, a negative amount, an
unknown restaurant) and lists them in `data/_manifest/`.

## Folder structure

```
.github/        unit tests and dbt parse on every push (GitHub Actions)
airflow/        DAGs: orders every 2 hours, masters daily
aws/            IAM and trust policies (placeholders only)
dbt/            staging, snapshots, dimensions, facts, tests
generator/      synthetic data generator
scripts/        bad file test
docs/           requirements, architecture, data model, screenshots
sql/01_setup/   stage, warehouse, role, service user
sql/02_raw/     raw tables, COPY, Snowpipe
sql/03_audit/   pipeline run log
sql/04_marts/   late order and SCD2 checks
tests/          unit tests
data/           generated files (not in Git)
```

Files in each `sql/` folder run in number order.

## Setup order

1. `sql/01_setup/01_s3_stage.sql`, then `sql/02_raw/01_tables.sql` and `03_snowpipe.sql`.
2. S3: event notification on `incoming/` to the pipe queue, and a 30 day expiry on `archive/`.
3. `sql/01_setup/02_access.sql` with your public key, then `sql/03_audit/01_pipeline_runs.sql`.
4. dbt: `pip install -r requirements-dbt.txt`, copy `dbt/profiles.yml.example` to `~/.dbt/profiles.yml`.
5. Airflow: install `requirements-airflow.txt` (see the note at its top), then copy `airflow/env.example` to `airflow/.env`.
