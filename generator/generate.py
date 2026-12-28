"""Synthetic food delivery data generator (standard library only).

The same --seed and --date always produce the same files, so a day can be safely
regenerated. Master data for a date is rebuilt from the start date by replaying
each day's changes, so no state file is needed.

    python3 generator/generate.py --date 2026-12-01
"""
import argparse
import csv
import json
import random
from datetime import date, datetime, time, timedelta
from pathlib import Path

START_DATE = date(2026, 12, 1)
# From this date the order count varies by day; earlier days have 500 orders.
VARIABLE_FROM = date(2026, 12, 3)
CITIES = ["Bengaluru", "Hyderabad", "Pune", "Chennai", "Mumbai"]
ZONES = ["North", "South", "East", "West", "Central"]
CUISINES = ["South Indian", "North Indian", "Chinese", "Biryani", "Pizza", "Desserts"]
FIRST_NAMES = ["Aarav", "Diya", "Ishaan", "Meera", "Kabir", "Anaya", "Rohan", "Sara", "Vivaan", "Tara"]
LAST_NAMES = ["Rao", "Sharma", "Iyer", "Patil", "Khan", "Das", "Nair", "Shetty", "Gupta", "Joshi"]
DISHES = ["Masala Dosa", "Idli Plate", "Paneer Tikka", "Veg Biryani", "Chicken Biryani",
          "Hakka Noodles", "Margherita Pizza", "Gulab Jamun", "Filter Coffee", "Butter Naan"]
N_CUSTOMERS, N_RESTAURANTS, N_RIDERS, ITEMS_PER_RESTAURANT = 500, 50, 80, 8
UNKNOWN_RESTAURANT_ID = "R99999"

ORDER_COLUMNS = ["order_id", "customer_id", "restaurant_id", "rider_id", "status",
                 "event_ts", "order_amount", "delivery_fee"]
ITEM_COLUMNS = ["order_id", "line_number", "menu_item_id", "quantity", "unit_price", "ordered_at"]


def rng(seed, *parts):
    return random.Random("|".join(str(p) for p in (seed, *parts)))


def money(value):
    return f"{value:.2f}"


def stamp(day, clock=time(0, 0)):
    return datetime.combine(day, clock).strftime("%Y-%m-%d %H:%M:%S")


def orders_on(seed, day):
    """Order volume for a date: different every day, higher on weekends, repeatable."""
    if day < VARIABLE_FROM:
        return 500
    low, high = (560, 720) if day.weekday() >= 5 else (420, 560)
    return rng(seed, "volume", day).randint(low, high)


def base_masters(seed):
    r = rng(seed, "base")
    created = stamp(START_DATE)

    def person():
        return f"{r.choice(FIRST_NAMES)} {r.choice(LAST_NAMES)}"

    customers = [{"customer_id": f"C{i:05d}", "customer_name": person(), "city": r.choice(CITIES),
                  "address": f"{r.randint(1, 999)}, {r.choice(ZONES)} Road", "updated_at": created}
                 for i in range(1, N_CUSTOMERS + 1)]
    restaurants = [{"restaurant_id": f"R{i:05d}", "restaurant_name": f"{r.choice(LAST_NAMES)} Kitchen {i}",
                    "city": r.choice(CITIES), "cuisine": r.choice(CUISINES),
                    "rating": f"{r.uniform(3.0, 4.9):.1f}", "commission_pct": money(r.choice([15, 18, 20, 22, 25])),
                    "updated_at": created}
                   for i in range(1, N_RESTAURANTS + 1)]
    menu_items = []
    for res in restaurants:
        for dish in r.sample(DISHES, ITEMS_PER_RESTAURANT):
            menu_items.append({"menu_item_id": f"M{len(menu_items) + 1:05d}",
                               "restaurant_id": res["restaurant_id"], "item_name": dish,
                               "price": money(r.randrange(60, 460, 10)), "updated_at": created})
    riders = [{"rider_id": f"D{i:05d}", "rider_name": person(), "zone": r.choice(ZONES),
               "updated_at": created} for i in range(1, N_RIDERS + 1)]
    return {"customers": customers, "restaurants": restaurants,
            "menu_items": menu_items, "riders": riders}


def apply_daily_changes(masters, seed, day):
    """Change a few rows so dbt snapshots have history to record."""
    r = rng(seed, "changes", day)
    now = stamp(day)
    for row in r.sample(masters["customers"], 5):
        row["address"] = f"{r.randint(1, 999)}, {r.choice(ZONES)} Road"
        row["updated_at"] = now
    for row in r.sample(masters["restaurants"], 2):
        row["rating"] = f"{r.uniform(3.0, 4.9):.1f}"
        row["commission_pct"] = money(r.choice([15, 18, 20, 22, 25]))
        row["updated_at"] = now
    for row in r.sample(masters["menu_items"], 6):
        row["price"] = money(float(row["price"]) + r.choice([10, 20, 30]))
        row["updated_at"] = now
    for row in r.sample(masters["riders"], 3):
        row["zone"] = r.choice([z for z in ZONES if z != row["zone"]])
        row["updated_at"] = now


def masters_for(seed, day):
    masters = base_masters(seed)
    current = START_DATE + timedelta(days=1)
    while current <= day:
        apply_daily_changes(masters, seed, current)
        current += timedelta(days=1)
    return masters


def orders_for(seed, day, orders_per_day):
    """Return (status events, order lines, ids of orders whose last event arrives next day)."""
    masters = masters_for(seed, day)
    r = rng(seed, "orders", day)
    menu = {}
    for item in masters["menu_items"]:
        menu.setdefault(item["restaurant_id"], []).append(item)

    events, lines = [], []
    for n in range(1, orders_per_day + 1):
        order_id = f"O{day:%Y%m%d}{n:05d}"
        restaurant_id = r.choice(masters["restaurants"])["restaurant_id"]
        placed = datetime.combine(day, time(8, 0)) + timedelta(seconds=r.randrange(14 * 3600))
        chosen = r.sample(menu[restaurant_id], r.randint(1, 3))
        amount = 0.0
        for line_number, item in enumerate(chosen, start=1):
            quantity = r.randint(1, 3)
            amount += quantity * float(item["price"])
            lines.append({"order_id": order_id, "line_number": line_number,
                          "menu_item_id": item["menu_item_id"], "quantity": quantity,
                          "unit_price": item["price"], "ordered_at": placed.strftime("%Y-%m-%d %H:%M:%S")})
        base = {"order_id": order_id, "customer_id": r.choice(masters["customers"])["customer_id"],
                "restaurant_id": restaurant_id, "rider_id": "", "order_amount": money(amount),
                "delivery_fee": money(r.choice([0, 20, 30, 40]))}
        rider_id = r.choice(masters["riders"])["rider_id"]
        if r.random() < 0.05:
            steps = [("placed", 0), ("cancelled", r.randint(2, 10))]
        else:
            accepted = r.randint(1, 5)
            picked = accepted + r.randint(10, 25)
            steps = [("placed", 0), ("accepted", accepted), ("picked_up", picked),
                     ("delivered", picked + r.randint(10, 30))]
        for status, minutes in steps:
            events.append({**base, "status": status,
                           "rider_id": rider_id if status in ("picked_up", "delivered") else "",
                           "event_ts": (placed + timedelta(minutes=minutes)).strftime("%Y-%m-%d %H:%M:%S")})

    delivered = [e["order_id"] for e in events if e["status"] == "delivered"]
    late_ids = sorted(rng(seed, "late", day).sample(delivered, min(3, len(delivered))))
    return events, lines, late_ids


def bad_orders(seed, day, events):
    """One order with a negative amount and one with a restaurant that does not exist."""
    r = rng(seed, "bad", day)
    templates = r.sample([e for e in events if e["status"] == "placed"], 2)
    negative = {**templates[0], "order_id": f"O{day:%Y%m%d}90001", "order_amount": "-100.00"}
    unknown = {**templates[1], "order_id": f"O{day:%Y%m%d}90002", "restaurant_id": UNKNOWN_RESTAURANT_ID}
    return [negative, unknown]


def write_csv(path, columns, rows):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=columns, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def batch_of(timestamp, batches):
    """Events are delivered in equal time windows between 08:00 and 24:00."""
    moment = datetime.strptime(timestamp, "%Y-%m-%d %H:%M:%S")
    seconds = (moment - datetime.combine(moment.date(), time(8, 0))).total_seconds()
    return min(batches - 1, max(0, int(seconds // (16 * 3600 / batches))))


def file_name(entity, day, start):
    """<entity>_<YYYYMMDD>_<HHMMSS>.csv, where the time is when the file's window starts."""
    return f"{entity}_{day:%Y%m%d}_{start:%H%M%S}.csv"


def window_start(day, index, batches):
    return datetime.combine(day, time(8, 0)) + timedelta(seconds=index * (16 * 3600 // batches))


def generate(day, seed=42, out="data", orders_per_day=None, batches=8):
    if day < START_DATE:
        raise ValueError(f"date must be {START_DATE} or later")
    out = Path(out)
    masters = masters_for(seed, day)
    for name, rows in masters.items():
        folder = out / name / f"{day}"
        for old in folder.glob(f"{name}_*.csv"):
            old.unlink()
        # A daily file covers the whole day, so its window starts at midnight.
        write_csv(folder / file_name(name, day, datetime.combine(day, time(0, 0))), list(rows[0]), rows)

    count = orders_per_day or orders_on(seed, day)
    events, lines, late_ids = orders_for(seed, day, count)
    bad = bad_orders(seed, day, events)

    on_time = [e for e in events if not (e["order_id"] in late_ids and e["status"] == "delivered")]
    buckets = [[] for _ in range(batches)]
    line_buckets = [[] for _ in range(batches)]
    for event in on_time + bad:
        buckets[batch_of(event["event_ts"], batches)].append(event)
    for line in lines:
        line_buckets[batch_of(line["ordered_at"], batches)].append(line)

    # Late events: yesterday's held "delivered" rows arrive in today's first file.
    late_arrivals = []
    if day > START_DATE:
        old_events, _, old_late_ids = orders_for(
            seed, day - timedelta(days=1), orders_per_day or orders_on(seed, day - timedelta(days=1)))
        late_arrivals = [e for e in old_events
                         if e["order_id"] in old_late_ids and e["status"] == "delivered"]
        buckets[0].extend(late_arrivals)

    # Duplicates: a few rows appear twice in the same file.
    dup_rng = rng(seed, "duplicates", day)
    duplicated = []
    for bucket in dup_rng.sample([b for b in buckets if b], min(3, sum(1 for b in buckets if b))):
        row = dup_rng.choice(bucket)
        bucket.append(dict(row))
        duplicated.append([row["order_id"], row["status"]])

    for name, columns, data, sort_keys in (
            ("orders", ORDER_COLUMNS, buckets, ("event_ts", "order_id")),
            ("order_items", ITEM_COLUMNS, line_buckets, ("ordered_at", "order_id", "line_number"))):
        folder = out / name / f"{day}"
        for old in folder.glob(f"{name}_*.csv"):
            old.unlink()
        for index, rows in enumerate(data):
            rows.sort(key=lambda row: tuple(row[k] for k in sort_keys))
            write_csv(folder / file_name(name, day, window_start(day, index, batches)), columns, rows)

    manifest = {
        "date": str(day), "seed": seed, "orders": count + len(bad),
        "cancelled": sum(1 for e in events if e["status"] == "cancelled"),
        "negative_amount_order": bad[0]["order_id"],
        "unknown_restaurant_order": bad[1]["order_id"],
        "duplicated_rows": sorted(duplicated),
        "held_for_next_day": late_ids,
        "late_from_previous_day": [e["order_id"] for e in late_arrivals],
    }
    manifest_path = out / "_manifest" / f"{day}.json"
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def main():
    parser = argparse.ArgumentParser(description="Generate one day of food delivery data.")
    parser.add_argument("--date", required=True, type=date.fromisoformat, help="YYYY-MM-DD")
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--out", default="data")
    parser.add_argument("--orders", type=int, help="fixed count; default varies by date")
    parser.add_argument("--batches", type=int, default=8)
    args = parser.parse_args()
    manifest = generate(args.date, args.seed, args.out, args.orders, args.batches)
    print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
