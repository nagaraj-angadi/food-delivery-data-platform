-- ------------------------------------------------------------
-- One row per file per pipeline run
-- ------------------------------------------------------------
USE ROLE ACCOUNTADMIN;

CREATE TABLE IF NOT EXISTS food_delivery.audit.pipeline_runs (
    run_id         STRING,
    dag_id         STRING,
    batch_id       STRING,
    entity         STRING,
    file_name      STRING,
    rows_in_file   NUMBER,
    rows_loaded    NUMBER,
    status         STRING,
    message        STRING,
    started_at     TIMESTAMP_NTZ,
    ended_at       TIMESTAMP_NTZ,
    _insert_ts     TIMESTAMP_NTZ DEFAULT SYSDATE()
);

GRANT SELECT, INSERT ON TABLE food_delivery.audit.pipeline_runs TO ROLE food_delivery_role;

SHOW GRANTS TO ROLE food_delivery_role;


-- ------------------------------------------------------------
-- Latest runs
-- ------------------------------------------------------------
SELECT
    dag_id,
    entity,
    batch_id,
    rows_in_file,
    rows_loaded,
    status
FROM food_delivery.audit.pipeline_runs
ORDER BY _insert_ts DESC, entity
LIMIT 20;


-- ------------------------------------------------------------
-- Runs for one day (example: 3 Dec): files loaded or failed
-- ------------------------------------------------------------
SELECT
    dag_id,
    status,
    COUNT(*)                   AS checks,
    COUNT(DISTINCT run_id)     AS runs,
    MAX(ended_at)              AS last_ended_utc
FROM food_delivery.audit.pipeline_runs
WHERE batch_id LIKE '20261203%'
GROUP BY dag_id, status
ORDER BY dag_id, status;
