"""Every 2 hours: the order files of the window that just ended.

Trigger one window:  airflow dags trigger food_delivery_orders --conf '{"day": "2026-12-01", "window": "080000"}'
"""
from datetime import datetime, timedelta, timezone

from airflow.sdk import Param, dag, get_current_context, task
from airflow.timetables.trigger import CronTriggerTimetable

from fd_common import pipeline

DEFAULTS = {"retries": 2, "retry_delay": timedelta(minutes=5), "on_failure_callback": pipeline.alert}


def run_time(context):
    return context.get("logical_date") or context["dag_run"].run_after


@dag(
    schedule=CronTriggerTimetable("5 0,10-22/2 * * *", timezone="UTC"),
    start_date=datetime(2026, 12, 1, tzinfo=timezone.utc),
    catchup=False,
    max_active_runs=1,
    default_args=DEFAULTS,
    params={
        "day": Param(None, type=["null", "string"], description="YYYY-MM-DD"),
        "window": Param(None, type=["null", "string"], description="080000, 100000 ... 220000"),
    },
    tags=["food-delivery"],
)
def food_delivery_orders():
    @task
    def extract():
        context = get_current_context()
        start = run_time(context) - timedelta(hours=2)
        day = context["params"]["day"] or start.date().isoformat()
        window = context["params"]["window"] or f"{start.hour - start.hour % 2:02d}0000"
        pipeline.generate(day)
        return pipeline.local_files(pipeline.ORDER_FEEDS, day, window)

    @task
    def upload(files):
        return pipeline.upload(files)

    @task
    def wait_for_snowpipe(files):
        context = get_current_context()
        pipeline.check_loaded(files, context["run_id"], context["dag"].dag_id)
        return files

    @task
    def transform(files):
        pipeline.dbt("build", "--select", "stg_order_events", "stg_order_items",
                     "rej_orders", "fact_orders", "fact_order_items")
        return files

    @task
    def archive(files):
        pipeline.archive(files)

    archive(transform(wait_for_snowpipe(upload(extract()))))


food_delivery_orders()
