import csv
import sys
import tempfile
import unittest
from datetime import date
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "generator"))
import generate as g  # noqa: E402

DAY1, DAY2 = date(2026, 12, 1), date(2026, 12, 2)


def files(root):
    return {str(p.relative_to(root)): p.read_bytes() for p in sorted(Path(root).rglob("*")) if p.is_file()}


def rows(root, name, day):
    found = []
    for path in sorted((Path(root) / name / str(day)).glob("*.csv")):
        with path.open(encoding="utf-8") as handle:
            found.extend(csv.DictReader(handle))
    return found


class GeneratorTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.out = cls.tmp.name
        cls.m1 = g.generate(DAY1, out=cls.out)
        cls.m2 = g.generate(DAY2, out=cls.out)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_same_seed_gives_same_files(self):
        with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory() as b:
            g.generate(DAY2, out=a)
            g.generate(DAY2, out=b)
            g.generate(DAY2, out=b)
            self.assertEqual(files(a), files(b))

    def test_other_seed_gives_other_data(self):
        with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory() as b:
            g.generate(DAY1, seed=1, out=a)
            g.generate(DAY1, seed=2, out=b)
            self.assertNotEqual(files(a), files(b))

    def test_only_the_planted_bad_rows_break_references(self):
        restaurants = {r["restaurant_id"] for r in rows(self.out, "restaurants", DAY2)}
        orders = rows(self.out, "orders", DAY2)
        self.assertEqual({o["order_id"] for o in orders if o["restaurant_id"] not in restaurants},
                         {self.m2["unknown_restaurant_order"]})
        self.assertEqual({o["order_id"] for o in orders if float(o["order_amount"]) < 0},
                         {self.m2["negative_amount_order"]})

    def test_late_events_arrive_next_day(self):
        delivered_day1 = {o["order_id"] for o in rows(self.out, "orders", DAY1) if o["status"] == "delivered"}
        delivered_day2 = {o["order_id"] for o in rows(self.out, "orders", DAY2) if o["status"] == "delivered"}
        held = set(self.m1["held_for_next_day"])
        self.assertTrue(held)
        self.assertFalse(held & delivered_day1)
        self.assertTrue(held <= delivered_day2)

    def test_duplicates_are_planted(self):
        keys = [(o["order_id"], o["status"]) for o in rows(self.out, "orders", DAY1)]
        self.assertEqual(len(keys) - len(set(keys)), len(self.m1["duplicated_rows"]))

    def test_prices_change_between_days(self):
        before = {r["menu_item_id"]: r["price"] for r in rows(self.out, "menu_items", DAY1)}
        after = {r["menu_item_id"]: r["price"] for r in rows(self.out, "menu_items", DAY2)}
        self.assertEqual(sum(1 for k in before if before[k] != after[k]), 6)

    def test_file_names_carry_the_window_start(self):
        def names(entity):
            return sorted(p.name for p in (Path(self.out) / entity / str(DAY1)).glob("*.csv"))

        self.assertEqual(names("orders"),
                         [f"orders_20261201_{hour:02d}0000.csv" for hour in range(8, 24, 2)])
        self.assertEqual(names("customers"), ["customers_20261201_000000.csv"])

    def test_order_volume_changes_every_day(self):
        counts = [g.orders_on(42, date(2026, 12, d)) for d in range(3, 17)]
        self.assertTrue(all(a != b for a, b in zip(counts, counts[1:])))
        self.assertEqual(g.orders_on(42, DAY1), 500)
        self.assertGreaterEqual(g.orders_on(42, date(2026, 12, 5)), 560)  # Saturday

    def test_order_amount_matches_lines(self):
        totals = {}
        for line in rows(self.out, "order_items", DAY1):
            totals[line["order_id"]] = totals.get(line["order_id"], 0) + int(line["quantity"]) * float(line["unit_price"])
        for order in rows(self.out, "orders", DAY1):
            if order["order_id"] in totals:
                self.assertAlmostEqual(float(order["order_amount"]), totals[order["order_id"]])


if __name__ == "__main__":
    unittest.main()
