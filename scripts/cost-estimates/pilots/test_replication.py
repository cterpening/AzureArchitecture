"""Check measured file changes and separately scoped replication charges."""

import unittest
from decimal import Decimal
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from pilots import replication

ASR = "eastus2-westus2"
ANF = "eastus-westus2"


def netapp(schedule, seed, normal, reverse):
    return replication.estimate(
        ANF,
        "illustrative",
        schedule=schedule,
        baseline_gib=seed,
        incremental_gib=normal,
        resync_gib=reverse,
    )


class ReplicationTests(unittest.TestCase):
    def test_replay_compares_each_interval_with_its_own_previous_image(self):
        result = replication.experiment()
        self.assertIsNone(result["azureTransferBytes"])
        self.assertIsNone(result["transferUSD"])
        for pattern, counts in [
            ("hot", (144, 24, 1)),
            ("mixed", (144 * 3, 24 * 8, 146)),
            ("spread", (576, 576, 576)),
        ]:
            values = result["patterns"][pattern]
            self.assertEqual(values["logicalWriteBytes"], 576 * 4096)
            expected = dict(zip(("10minutes", "hourly", "daily"), (n * 4096 for n in counts)))
            self.assertEqual(values["changedBlockBytes"], expected)

    def test_billed_gb_have_no_presumed_compression_or_internet_allowance(self):
        for gb, usd in (("0", "0"), ("1", "0.02"), ("125.5", "2.51"), ("0.001", "0.00002")):
            report = replication.estimate(ASR, "measured", delta_gb=gb)
            self.assertEqual(report["basis"], "measured")
            self.assertEqual(report["unit"], "GB")
            self.assertEqual(Decimal(report["incrementalMonthlyUSD"]), Decimal(usd))

    def test_netapp_charges_each_gib_once_regardless_of_hours(self):
        for schedule, usd in (("10minutes", "7.77"), ("hourly", "6.66"), ("daily", "6.105")):
            result = netapp(schedule, "40", "15", "0.5")
            self.assertEqual(result["unit"], "GiB")
            self.assertEqual(result["totalQuantity"], "55.5")
            self.assertEqual(Decimal(result["incrementalMonthlyUSD"]), Decimal(usd))

    def test_hourly_math_matches_microsofts_two_month_example(self):
        first = netapp("hourly", "500", "360", "0")
        second = netapp("hourly", "0", "359", "0.8")
        self.assertEqual(Decimal(first["incrementalMonthlyUSD"]), Decimal("103.20"))
        self.assertEqual(Decimal(second["incrementalMonthlyUSD"]), Decimal("43.176"))

    def test_reject_ambiguous_source_route_units_and_incomplete_month(self):
        for bad in ("", "-1", "NaN", "1e3", "1,024", "10 GB", None, 0, True):
            with self.assertRaises(ValueError):
                replication.estimate(ASR, "measured", delta_gb=bad)
            with self.assertRaises(ValueError):
                netapp("daily", bad, "0", "0")
        with self.assertRaises(ValueError):
            netapp("5minutes", "10", "0", "0")
        with self.assertRaises(ValueError):
            replication.estimate(ASR, "unknown", delta_gb="1")
        for route in (ANF, "westus2-eastus2"):
            with self.assertRaises(ValueError):
                replication.estimate(route, "measured", delta_gb="1")
        with self.assertRaises(ValueError):
            replication.estimate(ASR, "measured", delta_gb="1", resync_gib="1")

    def test_wrong_units_duplicate_rates_or_out_of_date_rates_do_not_price(self):
        original = replication.RATES.read_text(encoding="utf-8")
        with (
            TemporaryDirectory() as tmp,
            patch.object(replication, "RATES", Path(tmp) / "rates.csv"),
        ):
            for changed in (
                original.replace("1 GB,", "1 GiB,"),
                original + original.splitlines()[1] + "\n",
                original.replace("2018-02-01", "2028-02-01"),
                original.replace(",0.02,", ",-1,"),
            ):
                replication.RATES.write_text(changed, encoding="utf-8")
                with self.assertRaises(ValueError):
                    replication.estimate(ASR, "measured", delta_gb="1")
