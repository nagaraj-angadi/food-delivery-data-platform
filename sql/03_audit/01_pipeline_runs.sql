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
