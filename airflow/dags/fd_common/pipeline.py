"""Shared steps for the DAGs. Settings come from environment variables."""
import csv
import logging
import os
import smtplib
import subprocess
import sys
import time
from datetime import date, datetime, timezone
from email.message import EmailMessage
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[3]
DATA = PROJECT / "data"
MASTERS = ["customers", "restaurants", "menu_items", "riders"]
ORDER_FEEDS = ["orders", "order_items"]
log = logging.getLogger(__name__)


def schedule(cron):
    """FD_SCHEDULE=off means manual runs only, for loading past days."""
    if os.environ.get("FD_SCHEDULE") == "off":
        return None
    from airflow.timetables.trigger import CronTriggerTimetable
    return CronTriggerTimetable(cron, timezone="UTC")


def utc_now():
    return datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S")


def bucket():
    return os.environ["FD_BUCKET"]


def s3():
    import boto3
    return boto3.Session(profile_name=os.environ.get("AWS_PROFILE")).client("s3")


def snowflake():
    import snowflake.connector
    return snowflake.connector.connect(
        account=os.environ["SNOWFLAKE_ACCOUNT"],
        user=os.environ["SNOWFLAKE_USER"],
        private_key_file=os.environ["SNOWFLAKE_PRIVATE_KEY_PATH"],
        role="FOOD_DELIVERY_ROLE",
        warehouse="FOOD_DELIVERY_WH",
        database="FOOD_DELIVERY",
    )


def generate(day):
    subprocess.run([sys.executable, str(PROJECT / "generator" / "generate.py"),
                    "--date", day, "--out", str(DATA)], check=True)


def local_files(entities, day, hhmmss):
    """Paths relative to data/, for example orders/2026-12-01/orders_20261201_080000.csv."""
    compact = date.fromisoformat(day).strftime("%Y%m%d")
    return [f"{e}/{day}/{e}_{compact}_{hhmmss}.csv" for e in entities]


def upload(files):
    client = s3()
    for name in files:
        client.upload_file(str(DATA / name), bucket(), f"incoming/{name}")
        log.info("uploaded incoming/%s", name)
    return files


def copy_masters():
    """Run the COPY statements kept in sql/02_raw/02_load.sql."""
    script = (PROJECT / "sql" / "02_raw" / "02_load.sql").read_text(encoding="utf-8")
    with snowflake() as connection:
        for cursor in connection.execute_string(script, remove_comments=True):
            log.info("%s", cursor.fetchall()[:5])


def rows_in_file(name):
    with (DATA / name).open(newline="", encoding="utf-8", errors="replace") as handle:
        return sum(1 for _ in csv.DictReader(handle))


def move(name, target):
    client = s3()
    client.copy_object(Bucket=bucket(), Key=f"{target}/{name}",
                       CopySource={"Bucket": bucket(), "Key": f"incoming/{name}"})
    client.delete_object(Bucket=bucket(), Key=f"incoming/{name}")


def audit(rows):
    with snowflake() as connection:
        connection.cursor().executemany(
            "INSERT INTO food_delivery.audit.pipeline_runs (run_id, dag_id, batch_id, entity, "
            "file_name, rows_in_file, rows_loaded, status, message, started_at, ended_at) "
            "VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)", rows)


def check_loaded(files, run_id, dag_id, wait_seconds=600):
    """Wait until every row of every file is in RAW. Snowpipe loads in the background."""
    started = utc_now()
    expected = {name: rows_in_file(name) for name in files}
    loaded = dict.fromkeys(files, 0)
    deadline = time.time() + wait_seconds
    with snowflake() as connection:
        while True:
            for name in files:
                entity = name.split("/")[0]
                if entity not in MASTERS + ORDER_FEEDS:
                    raise ValueError(f"unknown entity {entity}")
                cursor = connection.cursor().execute(
                    f"SELECT COUNT(*) FROM food_delivery.raw.{entity} WHERE _file_name = %s",
                    (f"incoming/{name}",))
                loaded[name] = cursor.fetchone()[0]
            if loaded == expected or time.time() > deadline:
                break
            time.sleep(20)

    rows = []
    for name in files:
        entity, _, file_name = name.split("/")
        batch = file_name[len(entity) + 1:-4]
        status = "LOADED" if loaded[name] == expected[name] else "FAILED"
        rows.append((run_id, dag_id, batch, entity, name, expected[name], loaded[name], status, "",
                     started, utc_now()))
    audit(rows)

    failed = [r[4] for r in rows if r[7] == "FAILED"]
    for name in failed:
        move(name, "error")
    if failed:
        raise RuntimeError(f"files did not load completely, moved to error/: {failed}")


def archive(files):
    for name in files:
        move(name, "archive")
        log.info("archived %s", name)


def dbt(*arguments):
    subprocess.run([os.environ.get("DBT_BIN", "dbt"), *arguments,
                    "--project-dir", str(PROJECT / "dbt")], check=True)


def alert(context):
    """Log every failure; also email it when SMTP settings are present."""
    task = context["task_instance"]
    text = f"{task.dag_id}.{task.task_id} failed at {datetime.now():%Y-%m-%d %H:%M}"
    log.error(text)
    if not os.environ.get("SMTP_HOST"):
        return
    message = EmailMessage()
    message["Subject"] = text
    message["From"] = os.environ["SMTP_USER"]
    message["To"] = os.environ["ALERT_EMAIL"]
    message.set_content(f"{text}\n\n{context.get('exception')}")
    with smtplib.SMTP(os.environ["SMTP_HOST"], 587) as server:
        server.starttls()
        server.login(os.environ["SMTP_USER"], os.environ["SMTP_PASSWORD"])
        server.send_message(message)
