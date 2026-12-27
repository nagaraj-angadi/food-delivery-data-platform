"""Once a day: master files, history snapshots and dimensions.

Trigger for one day:  airflow dags trigger food_delivery_daily --conf '{"day": "2026-12-02"}'
Run past days in order, one at a time, so the history is correct.
"""
from datetime import datetime, timedelta, timezone

from airflow.sdk import Param, dag, get_current_context, task
from airflow.timetables.trigger import CronTriggerTimetable

from fd_common import pipeline

DEFAULTS = {"retries": 2, "retry_delay": timedelta(minutes=5), "on_failure_callback": pipeline.alert}


def run_time(context):
    return context.get("logical_date") or context["dag_run"].run_after


@dag(
    schedule=CronTriggerTimetable("0 1 * * *", timezone="UTC"),
    start_date=datetime(2026, 12, 1, tzinfo=timezone.utc),
    catchup=False,
    max_active_runs=1,
    default_args=DEFAULTS,
    params={"day": Param(None, type=["null", "string"], description="YYYY-MM-DD")},
    tags=["food-delivery"],
)
def food_delivery_daily():
    @task
    def extract():
        context = get_current_context()
        day = context["params"]["day"] or run_time(context).date().isoformat()
        pipeline.generate(day)
        return pipeline.local_files(pipeline.MASTERS, day, "000000")

    @task
    def upload(files):
        return pipeline.upload(files)

    @task
    def load(files):
        context = get_current_context()
        pipeline.copy_masters()
        pipeline.check_loaded(files, context["run_id"], context["dag"].dag_id)
        return files

    @task
    def transform(files):
        # Staging, snapshots and dimensions; facts belong to the orders DAG.
        pipeline.dbt("build", "--select", "stg_customers", "stg_restaurants", "stg_menu_items",
                     "stg_riders", "path:snapshots", "path:models/marts/dimensions")
        return files

    @task
    def archive(files):
        pipeline.archive(files)

    archive(transform(load(upload(extract()))))


food_delivery_daily()
