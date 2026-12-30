# Running and verifying the pipeline

How the parts connect, how to start them, and how to check the result.
Commands are for Ubuntu (Linux or WSL) and run from the repository root.

## How the parts connect

```mermaid
flowchart LR
    AF[Airflow DAGs] -->|imports| P[fd_common/pipeline.py]
    P -->|runs| G[generator/generate.py]
    P -->|boto3| S3[(AWS S3)]
    P -->|Python connector| SF[(Snowflake)]
    P -->|runs dbt build| D[dbt]
    D -->|sends SQL| SF
    S3 -->|Snowpipe| SF
```

| From | To | How | Settings come from |
|---|---|---|---|
| Airflow | DAG files | reads the DAGs folder | `AIRFLOW__CORE__DAGS_FOLDER` |
| Python | S3 | `boto3` | `AWS_PROFILE`, `FD_BUCKET` |
| Python | Snowflake | Snowflake connector, key pair | `SNOWFLAKE_*` variables |
| dbt | Snowflake | `dbt-snowflake`, key pair | `~/.dbt/profiles.yml`, which reads `SNOWFLAKE_*` |

Airflow decides when a step runs. dbt turns the model files into SQL.
Snowflake runs the SQL and stores the data.

## How dbt finds its files

`dbt build` must know the project folder: run it inside `dbt/`, or pass
`--project-dir dbt`. From there it:

1. Reads `dbt_project.yml`, which lists the folders to scan (`models`,
   `snapshots`, `macros`, `tests`) and names the connection profile.
2. Opens that profile in `~/.dbt/profiles.yml`.
3. Orders the work using `source()` and `ref()`.
4. Runs models, snapshots and tests in Snowflake.

## What `pipeline.py` does

`airflow/dags/fd_common/pipeline.py` holds the steps both DAGs share.

| Function | Purpose |
|---|---|
| `generate` | create the day's files |
| `local_files` | list the file names for a day and window |
| `upload` | copy files to `incoming/` |
| `copy_masters` | run the `COPY` statements for master files |
| `check_loaded` | wait until loaded rows equal file rows, write the run log, move failed files to `error/` |
| `archive` | move loaded files to `archive/` |
| `dbt` | run a `dbt` command; the task fails if dbt fails |
| `alert` | log a failed task and send email if configured |
| `schedule` | return no schedule when `FD_SCHEDULE=off` |

## Load the settings

Run this once in every new terminal. `airflow/.env` is not in Git.

```bash
set -a; source airflow/.env; set +a
```

## Run dbt by hand

```bash
source ~/venvs/dbt/bin/activate
cd dbt
dbt debug                          # test the connection
dbt ls                             # list everything dbt found
dbt build --select stg_customers   # one model and its tests
dbt build                          # all models, snapshots and tests
cd ..
```

## Open Airflow in the browser

```bash
source ~/venvs/airflow/bin/activate
airflow standalone
```

Keep this terminal open and go to <http://localhost:8080>. The user is `admin`.
The password is printed at first start and saved in
`$AIRFLOW_HOME/simple_auth_manager_passwords.json.generated`. `Ctrl+C` stops
Airflow.

| DAG | Scheduled (UTC) | Tasks |
|---|---|---|
| `food_delivery_daily` | 01:00 | extract, upload, load, transform, archive |
| `food_delivery_orders` | 00:05, then every 2 hours from 10:05 to 22:05 | extract, upload, wait_for_snowpipe, transform, archive |

With `FD_SCHEDULE=off` the DAGs run only when triggered. A trigger uploads files
and loads Snowflake. Load the daily files for a day before its orders.

```bash
airflow dags trigger food_delivery_daily --conf '{"day": "2026-12-02"}'
airflow dags trigger food_delivery_orders --conf '{"day": "2026-12-02", "window": "080000"}'
```

A DAG must be unpaused (the switch next to its name) before a triggered run starts.

## Verify a run

| Check | Where | Expected |
|---|---|---|
| Tasks finished | Airflow, DAG grid view | all green; open a task to read its log |
| Files moved | S3 console | loaded files in `archive/`, none left in `error/` |
| Rows in raw | `sql/02_raw/04_checks.sql` | files and rows per table |
| Run log | "Latest runs" in `sql/03_audit/01_pipeline_runs.sql` | status `LOADED`, file rows equal loaded rows |
| Facts and history | `sql/04_marts/01_checks.sql` | late orders updated, two versions for moved customers |
| Data quality | output of `dbt build` | no errors |
