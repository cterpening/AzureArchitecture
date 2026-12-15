"""Exercise the workload CLI from blank input to incomplete and scoped output."""

import csv
import io
import json
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from decimal import Decimal
from pathlib import Path
from unittest.mock import patch

import workload_quote as q


class QuoteTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.book = q.RateBook()

    def estimate(self, request):
        return q.estimate(q.read_input(q.encode(request)), self.book)

    def test_all_templates_and_comparisons(self):
        with (q.ROOT / "catalog/cost-workload-ranges.csv").open(
            encoding="utf-8-sig", newline=""
        ) as stream:
            rows = list(csv.DictReader(stream))
        paths = {r["Path"] for r in rows} - {r["Path"] for r in rows if r["MonthlyUSD"]}
        self.assertEqual(paths, {p.path for p in q.PROFILES.values()})
        self.assertEqual(len(paths), 16)
        for name, p in q.PROFILES.items():
            for basis in q.BASES:
                with self.subTest(name=name, basis=basis):
                    request = q.template(name, basis)
                    self.assertEqual(request, q.template(p.path, basis))
                    result = self.estimate(request)
                    self.assertIsNone(result["knownSubtotalUSD"])
                    self.assertIsNone(result["totalUSD"])
                    missing = {issue["field"] for issue in result["issues"]}
                    for item in p.items:
                        self.assertIn("inputs." + item.key + ".quantity", missing)
                        self.assertTrue(item.hint and item.unit)
                    self.assertEqual(len(request["inputs"]), len(p.items))
        rows = list(q.compare(book=self.book))
        self.assertEqual(len(rows), 128)
        self.assertTrue(all(r["TotalMonthlyUSD"] is None and r["UnpricedInputs"] for r in rows))
        self.assertEqual({r["Id"] for r in rows if r["KnownMonthlyUSD"] is None}, {"edge"})
        self.assertEqual(q.render(rows), q.REPORT.read_text(encoding="utf-8"))

    def test_public_cdc_example_and_quoted_completion(self):
        path = Path(__file__).with_name("quote-example.json")
        request = q.read_input(path.read_text(encoding="utf-8"))
        result = self.estimate(request)
        self.assertEqual(result["knownSubtotalUSD"], "7.26")
        self.assertIsNone(result["totalUSD"])
        self.assertEqual(
            {issue["field"] for issue in result["issues"]},
            {
                f"inputs.{name}.{key}"
                for name in ("replication", "transfer")
                for key in ("quantity", "unitUSD", "source")
            },
        )
        request["inputs"]["replication"].update(quantity=1, unitUSD="25.00", source="synthetic")
        request["inputs"]["transfer"].update(quantity=0, source="covered in test")
        complete = self.estimate(request)
        self.assertEqual(complete["totalUSD"], "32.26")
        self.assertFalse(complete["issues"])

    def test_partial_and_explicit_zero(self):
        request = q.template("network-security", "incremental")
        logs = request["inputs"]["analyticsGB"]
        logs["quantity"] = 10
        result = self.estimate(request)
        self.assertIn("inputs.analyticsGB.prior", {x["field"] for x in result["issues"]})
        self.assertIsNone(result["knownSubtotalUSD"])
        logs["prior"] = 0
        result = self.estimate(request)
        self.assertEqual(result["knownSubtotalUSD"], "11.50")
        self.assertIsNone(result["totalUSD"])
        logs["prior"] = 5
        request["inputs"]["retainedGBMonths"]["quantity"] = 0
        charge = request["inputs"]["networkSecurity"]
        charge["quantity"] = 0
        result = self.estimate(request)
        self.assertEqual(result["knownSubtotalUSD"], "23.00")
        self.assertEqual([i["field"] for i in result["issues"]], ["inputs.networkSecurity.source"])
        charge["source"] = "Covered by owner"
        self.assertEqual(self.estimate(request)["totalUSD"], "23.00")
        logs.update(quantity=0, prior=None)
        self.assertEqual(self.estimate(request)["totalUSD"], "0.00")

    def test_local_quote_uses_source_and_unit_rate(self):
        request = q.template("edge", "standalone")
        for k, n, price in [("storage", 100, "0.02"), ("compute", 40, "0.1"), ("relay", 1, "3.25")]:
            request["inputs"][k].update(quantity=n, unitUSD=price, source="synthetic test")
        answer = self.estimate(request)
        self.assertEqual(answer["totalUSD"], "9.25")
        self.assertEqual(answer["issues"], [])
        request["inputs"]["relay"]["unitUSD"] = None
        answer = self.estimate(request)
        self.assertEqual(answer["knownSubtotalUSD"], "6.00")
        self.assertIsNone(answer["totalUSD"])

    def test_typos_and_invalid_inputs_do_not_discard_other_prices(self):
        request = q.template("cdc", "incremental", "M")
        fields = request["inputs"]
        fields["ingressEvent"] = fields.pop("ingressEvents")
        fields["throughputUnitHours"].update(quantity=1)
        fields["captureUnitHours"]["unit"] = "days"
        result = self.estimate(request)
        self.assertEqual(result["knownSubtotalUSD"], "0.03")
        issues = {e["field"]: e["kind"] for e in result["issues"]}
        self.assertEqual(issues["inputs.ingressEvent"], "unknown")
        self.assertEqual(issues["inputs.ingressEvents.quantity"], "missing")
        self.assertEqual(issues["inputs.captureUnitHours.unit"], "invalid")
        request = q.template("cdc", "incremental", "M")
        for value in [-1, True, "inf", "NaN", "1.5", {}, [], 10**16, "1,000"]:
            request["inputs"]["ingressEvents"]["quantity"] = value
            with self.subTest(value=value):
                result = self.estimate(request)
                self.assertIn(
                    "inputs.ingressEvents.quantity", [i["field"] for i in result["issues"]]
                )
                self.assertIsNone(result["totalUSD"])
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            q.read_input('{"inputs":{"a":0,"a":1}}')

    def test_basis_case_and_region_guard(self):
        req = q.template("cdc", "incremental", "M")
        for overrides in [
            dict(basis="other"),
            dict(region="eastus"),
            dict(case="unknown"),
            dict(inputs=[]),
            dict(example="unknown"),
            dict(price=123),
        ]:
            with self.assertRaises(ValueError):
                self.estimate(dict(req, **overrides))
        req["basis"] = "standalone"
        self.assertIn(
            "inputs.throughputUnitHours.quantity",
            [i["field"] for i in self.estimate(req)["issues"]],
        )

    def test_linked_rates_atomic_and_other_lines_survive(self):
        book = q.RateBook()
        price = book.price

        def without_memory(meter_id, *args, **kwargs):
            if meter_id.startswith("da514b4f"):
                raise q.RateError("Missing memory meter")
            return price(meter_id, *args, **kwargs)

        with patch.object(book, "price", side_effect=without_memory):
            result = q.estimate(q.template("ibm-mq", "standalone", "M"), book)
        self.assertEqual(result["knownSubtotalUSD"], "0.24")
        self.assertEqual(result["issues"][0]["kind"], "rate")
        self.assertIsNone(result["lines"][0]["monthlyUSD"])
        self.assertIsNone(result["totalUSD"])

    def test_microcharges_exact_and_aggregate_before_rounding(self):
        req = q.template("ibm-mq", "incremental", "M")
        for key in ("blobWrites", "blobReads", "queueWrites"):
            req["inputs"][key]["quantity"] = 1000
        req["inputs"]["hotGBMonths"]["quantity"] = 0
        answer = self.estimate(req)
        self.assertEqual(Decimal(answer["knownSubtotalUSD"]), Decimal("0.0058"))
        req["inputs"]["hotGBMonths"]["quantity"] = 10
        self.assertEqual(self.estimate(req)["knownSubtotalUSD"], "0.19")

    def test_cli_feedback_and_no_overwrite(self):
        with tempfile.TemporaryDirectory() as folder:
            form = Path(folder) / "request.json"
            report = Path(folder) / "report.json"
            self.assertEqual(
                q.main(
                    [
                        "template",
                        "cdc",
                        "--basis",
                        "incremental",
                        "--size",
                        "M",
                        "--output",
                        str(form),
                    ]
                ),
                0,
            )
            self.assertEqual(q.main(["estimate", str(form), "--output", str(report)]), 1)
            original = report.read_text(encoding="utf-8")
            data = json.loads(original)
            self.assertEqual(data["knownSubtotalUSD"], "0.73")
            self.assertIsNone(data["totalUSD"])
            with self.assertRaises(SystemExit), redirect_stderr(io.StringIO()):
                q.main(["estimate", str(form), "--output", str(report)])
            self.assertEqual(report.read_text(encoding="utf-8"), original)
            with (
                patch("sys.stdin", io.StringIO(form.read_text())),
                redirect_stdout(io.StringIO()) as output,
            ):
                self.assertEqual(q.main(["estimate", "-"]), 1)
                self.assertEqual(json.loads(output.getvalue()), data)
