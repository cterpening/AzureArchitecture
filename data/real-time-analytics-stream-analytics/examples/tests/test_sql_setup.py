from pathlib import Path
import re
import sqlite3
import unittest


class StreamAnalyticsSql(unittest.TestCase):
    def test_view_is_a_separate_batch_and_output_columns_exist(self):
        examples = Path(__file__).resolve().parents[1]
        sql = (examples / "create-table.sql").read_text(encoding="utf-8")
        batches = re.split(r"(?im)^\s*GO\s*$", re.sub(r"--[^\n]*", "", sql))
        self.assertEqual(len(batches), 3)
        table, view, queries = batches
        self.assertRegex(view.strip(), r"^CREATE OR ALTER VIEW dbo\.RecentAggregations")
        self.assertEqual(view.count(";"), 1)
        self.assertTrue(queries.strip().startswith("SELECT"))
        columns = ("EventType", "EventCount", "AvgValue", "MinValue", "MaxValue", "WindowEnd")
        transformation = (examples.parent / "terraform/locals.tf").read_text(encoding="utf-8")
        for column in columns:
            with self.subTest(column=column):
                self.assertRegex(table, rf"(?m)^\s*{column}\s+\w+")
                self.assertRegex(transformation, rf"\b{column}\b")

    def test_weekly_average_weights_by_event_count(self):
        sql = (Path(__file__).resolve().parents[1] / "create-table.sql").read_text(encoding="utf-8")
        # Exercise the aggregate expression from the shipped query on unequal window sizes.
        expression, = re.findall(r"^    (.+) AS AvgValue,$", sql, re.M)
        with sqlite3.connect(":memory:") as db:
            query = f"WITH windows(AvgValue, EventCount) AS (VALUES (10.0, 3), (90.0, 1)) SELECT {expression} FROM windows"
            self.assertEqual(db.execute(query).fetchone()[0], 30.0)
