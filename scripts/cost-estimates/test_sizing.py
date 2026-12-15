"""Offline checks for the usage imports and their published totals."""

import csv
import unittest
from decimal import Decimal as D
from pathlib import Path
from tempfile import TemporaryDirectory

import sizing

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream, strict=True))


class SizingTests(unittest.TestCase):
    def test_mixed_inputs_keep_capacity(self):
        row = dict(
            ServiceId="Mgmt_Grafana",
            Notes="Example. User mix.",
            GrafanaUsers="5",
            GrafanaNodes="2",
            HoursPerMonth="730",
        )
        result = sizing.resized(row, "S")
        self.assertEqual(result["GrafanaUsers"], "2")
        self.assertEqual(result["GrafanaNodes"], "2")
        self.assertEqual(result["HoursPerMonth"], "730")
        self.assertEqual(sizing.resized(row, "M"), row)
        self.assertEqual(row["GrafanaUsers"], "5")
        with self.assertRaises(ValueError):
            sizing.resized(result, "XL")

    def test_file_sync_export_caps_storage_and_preserves_write_demand(self):
        path = ROOT / "storage/azure-file-sync/examples/cost-estimate/inventory.csv"
        with TemporaryDirectory() as tmp:
            output = Path(tmp) / "xl.csv"
            sizing.create(path, output, "XL")
            files, servers, logs = read(output)
            self.assertEqual(files["CapacityGB"], "50")
            self.assertEqual(files["Transactions10K"], "10")
            self.assertIn("50 GiB share quota", files["Notes"])
            self.assertEqual(servers["RegisteredServerCount"], "20")
            self.assertEqual(logs["IngestedGB"], "100")
        original = read(path)[0]
        self.assertEqual(sizing.resized(original, "L")["CapacityGB"], "40")
        self.assertEqual(sizing.resized(original, "M"), original)

    def test_pilot(self):
        path = ROOT / "web/signalr-realtime/examples/cost-estimate/inventory.csv"
        signal, plan, logs = read(path)
        small = sizing.resized(signal, "S")
        self.assertEqual(D(small["MessagesMillions"]), D(signal["MessagesMillions"]) / 4)
        self.assertEqual(small["UnitDays"], signal["UnitDays"])
        self.assertEqual(sizing.resized(plan, "XL"), plan)
        self.assertEqual(sizing.resized(logs, "S")["IngestedGB"], "2.5")

    def test_unchanged_or_invalid(self):
        for note in ("Capacity. Monthly plan.", "Measured from usage report."):
            row = dict(ServiceId="Starter_AzureCopy", Quantity="40", Notes=note)
            self.assertEqual(sizing.resized(row, "L"), row)
        row = dict(
            ServiceId="Containers_ACI",
            Notes="Example. Example runtime of 730 total group-hours.",
            VcpuHours="730",
        )
        self.assertEqual(sizing.resized(row, "XL"), row)
        for key, val in [
            ("Unknown", "10"),
            ("Starter_AzureCopy", ""),
            ("Starter_JobCPU", "-5"),
            ("Starter_JobCPU", "NaN"),
        ]:
            with self.assertRaises(ValueError):
                sizing.resized(dict(ServiceId=key, Quantity=val, Notes="Example. Unverified."), "L")

    def test_sized_csv(self):
        path = ROOT / "web/basic-web-application/examples/cost-estimate/inventory.csv"
        with TemporaryDirectory() as tmp:
            output = Path(tmp) / "out.csv"
            self.assertEqual(sizing.create(path, output, "L"), 2)
            actual = read(output)
            self.assertEqual(actual, [sizing.resized(r, "L") for r in read(path)])
            self.assertEqual([r["IngestedGB"] for r in actual if r["IngestedGB"]], ["40"])
            with self.assertRaises(FileExistsError):
                sizing.create(path, output, "L")

    def test_catalog(self):
        rows = read(ROOT / "catalog/cost-scenarios.csv")
        baseline = read(ROOT / "catalog/cost-estimates.csv")
        self.assertEqual([r["Path"] for r in rows], [r["Path"] for r in baseline])
        for entry, scenario in zip(baseline, rows, strict=True):
            with self.subTest(case=entry["Path"]):
                for field in (
                    "Status",
                    "Scope",
                    "Region",
                    "TestInputs",
                    "Currency",
                    "Snapshot",
                    "Details",
                ):
                    self.assertEqual(entry[field], scenario[field])
                blocked = entry["Status"] == "Blocked"
                detail = ROOT / entry["Details"]
                text = detail.read_text(encoding="utf-8")
                self.assertIn("SIZING.md", text)
                self.assertIn("SUPPLEMENTAL.md", text)
                imported = [] if blocked else read(detail.with_name("inventory.csv"))
                scaled = sum(bool(sizing.usage_fields(r)) for r in imported)
                self.assertEqual(int(scenario["UsageRowsScaled"]), scaled)
                for period in ("Day", "Month", "Year"):
                    amounts = [scenario[f"{size}_{period}"] for size in sizing.FACTORS]
                    self.assertEqual(entry["PricedSubtotal" + period], amounts[1])
                    if blocked:
                        self.assertEqual(amounts, [""] * 4)
                    else:
                        self.assertEqual(list(map(D, amounts)), sorted(map(D, amounts)))
                    if not scaled:
                        self.assertEqual(len(set(amounts)), 1)


if __name__ == "__main__":
    unittest.main()
