"""Prove that a file Snowflake cannot read ends up in error/ and in the audit table.

Run with the Airflow environment loaded:
    ~/venvs/airflow/bin/python scripts/bad_file_test.py
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "airflow" / "dags"))

from fd_common import pipeline  # noqa: E402

# A made-up batch time, so no real file is touched
NAME = "orders/2026-12-03/orders_20261203_235900.csv"

HEADER = "order_id,customer_id,restaurant_id,rider_id,status,event_ts,order_amount,delivery_fee\n"

# The text after the closing quote makes the line unreadable for Snowflake
BAD_LINE = '"BADFILE"x,C00001,R0001,D001,placed,2026-12-03 23:59:00,100,20\n'


def main():
    path = pipeline.DATA / NAME
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(HEADER + BAD_LINE, encoding="utf-8")

    pipeline.upload([NAME])
    print("Uploaded the bad file. Waiting up to 2 minutes for Snowpipe...")
    try:
        pipeline.check_loaded([NAME], "bad-file-test", "manual_test", wait_seconds=120)
    except RuntimeError as error:
        print(f"PASS: {error}")
        return 0
    print("FAIL: the bad file was loaded")
    return 1


if __name__ == "__main__":
    sys.exit(main())
