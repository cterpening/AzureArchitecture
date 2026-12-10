import unittest

from experiment import PROFILE, run, summarize


class CapacityModelTests(unittest.TestCase):
    def test_real_loopback_workload_completes_both_trials(self):
        report = run()
        self.assertEqual("product-lookup-v1", report["profile"]["profile"])
        self.assertEqual([1, 2], [trial["slots"] for trial in report["trials"]])
        for trial in report["trials"]:
            self.assertEqual(PROFILE["clients"] * PROFILE["requests_per_client"], trial["attempts"])
            self.assertEqual(trial["attempts"], trial["successful"])
            self.assertGreater(trial["p95_ms"], 0)
            self.assertAlmostEqual(trial["goodput_rps"], trial["successful"] / trial["elapsed_seconds"])
        single, double = report["trials"]
        self.assertLess(single["modeled_ceiling_rps"], PROFILE["target_goodput_rps"])
        self.assertGreater(double["modeled_ceiling_rps"], PROFILE["target_goodput_rps"])

    def test_error_and_slow_tail_consume_budget(self):
        trial = summarize(2, [(True, 30)] * 18 + [(True, 120), (False, 200)], 1)
        self.assertEqual(120, trial["p95_ms"])
        self.assertEqual(19, trial["goodput_rps"])
        self.assertEqual(0.95, trial["availability"])
        self.assertFalse(any(trial["slo_checks"].values()))
        self.assertFalse(trial["meets_all_slos"])

    def test_target_boundaries_are_inclusive(self):
        trial = summarize(2, [(True, PROFILE["target_p95_ms"])] * 40, 1)
        self.assertTrue(trial["meets_all_slos"])


if __name__ == "__main__":
    unittest.main()
