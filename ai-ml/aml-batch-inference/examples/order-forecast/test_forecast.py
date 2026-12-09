from datetime import date
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from forecast import Predictor, assets, canonical, evaluate, fit, observations, publish


HERE = Path(__file__).resolve().parent
CUTOFF = date(2026, 1, 5)


class ForecastTests(unittest.TestCase):
    def test_time_split_and_last_order_baseline(self):
        groups = observations(HERE / "orders.csv")
        bundle = fit(groups, CUTOFF)
        pred = Predictor(bundle)
        self.assertEqual(evaluate(groups, pred, CUTOFF), {"pairs": 2, "mae": 0, "last_order_mae": 1})
        self.assertEqual(pred.score("north", "blue")["quantity"], 12)
        self.assertEqual(pred.score("south", "blue")["quantity"], 25)
        groups["north", "blue"][date(2026, 1, 6)] = 999
        self.assertEqual(fit(groups, CUTOFF), bundle)
        self.assertGreater(evaluate(groups, pred, CUTOFF)["mae"], 0)

    def test_parallel_training_and_cold_start(self):
        groups = observations(HERE / "orders.csv")
        bundle = fit(groups, CUTOFF, workers=2)
        self.assertEqual(bundle, fit(groups, CUTOFF))
        pred = Predictor(bundle)
        self.assertEqual(pred.score("new", "blue")["route"], "sku_fallback")
        self.assertEqual(pred.score("new", "unknown")["route"], "global_fallback")
        self.assertEqual([e[0] for e in assets(bundle)][-1], "order-family")
        self.assertEqual(len(set(e[1] for e in assets(bundle))), 3)
        with self.assertRaises(ValueError):
            fit(groups, date(2025, 12, 31))

    def test_incomplete_bad_and_ambiguous_orders(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / "orders.csv"
            for row in ["north,blue,2026-01-01,-1", "north,blue,2026-01-01,1.5",
                        "north,,2026-01-01,1", "north,blue,2026-13-51,2",
                        "north,blue,2026-01-01,1\nnorth,blue,2026-01-01,2"]:
                p.write_text("store,sku,date,quantity\n" + row, encoding="utf-8")
                with self.subTest(row=row), self.assertRaises(ValueError):
                    observations(p)

    def test_trained_version_replay_and_conflict(self):
        groups = observations(HERE / "orders.csv")
        bundle = fit(groups, CUTOFF)
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / "model.json"
            publish(p, canonical(bundle))
            publish(p, canonical(bundle))
            bundle["model"]["entities"][0]["level"] += 1
            with self.assertRaisesRegex(ValueError, "checksum"):
                Predictor(bundle)
            with self.assertRaisesRegex(ValueError, "different bytes"):
                publish(p, canonical(bundle))
            self.assertNotEqual(json.loads(p.read_bytes()), bundle)

    def test_train_then_score_using_the_normal_entry_points(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp)
            cli = [sys.executable, str(HERE / "forecast.py")]
            train = cli + ["train", "--orders", str(HERE / "orders.csv"), "--cutoff", str(CUTOFF),
                           "--models", str(out / "models"), "--evaluation", str(out / "evaluation")]
            subprocess.run(train, check=True)
            subprocess.run(train, check=True)
            self.assertEqual(len(list((out / "models" / "entities").glob("*/model.json"))), 2)
            subprocess.run(cli + ["score", "--models", str(out / "models" / "family"),
                                  "--requests", str(HERE / "requests.csv"), "--out", str(out)], check=True)
            rows = [json.loads(line) for line in (out / "predictions.jsonl").read_text().splitlines()]
            self.assertEqual([r["route"] for r in rows], ["entity", "entity", "sku_fallback", "global_fallback"])
            self.assertEqual(len({r["version"] for r in rows}), 1)


if __name__ == "__main__":
    unittest.main()
