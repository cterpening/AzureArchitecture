"""Check service selection, guided Excel inputs and pricing feedback."""

import io
import json
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

import workload_quote as quotes
import workload_sheets as sheets
from openpyxl import load_workbook
from quote_form import FIRST, questions
from quote_selection import TITLES


class WorkloadSheetTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.path = Path(directory.name) / "estimate.xlsx"

    def test_all_profiles_round_trip_and_no_cross_case_total(self):
        for basis in quotes.BASES:
            path = self.path.with_name(basis + ".xlsx")
            sheets.create(path, list(quotes.PROFILES), basis)
            wb = load_workbook(path)
            self.assertEqual(wb.sheetnames, ["Workloads", *TITLES.values()])
            index = wb["Workloads"]
            self.assertEqual(index["C10"].value, basis.title())
            self.assertEqual(index["B10"].hyperlink.location, "'Mainframe CDC'!D9")
            self.assertEqual(index.data_validations.count, 1)
            book = quotes.RateBook()
            for name, title in TITLES.items():
                request = quotes.template(name, basis, "M")
                ws = wb[title]
                self.assertEqual(ws.freeze_panes, "C9")
                self.assertTrue(ws["B5"].hyperlink.location.startswith("'Workloads'!C"))
                for n, field in enumerate(questions(name), FIRST):
                    self.assertIsNone(ws[f"D{n}"].value)
                    self.assertEqual(ws[f"E{n}"].data_type, "f")
                    ws[f"D{n}"] = request["inputs"][field.key][field.part]
            wb.save(path)
            actual = sheets.review(path)
            self.assertEqual(len(actual["workloads"]), 16)
            self.assertNotIn("totalUSD", actual)
            for result in actual["workloads"]:
                expect = quotes.estimate(quotes.template(result["id"], basis, "M"), book)
                self.assertEqual(result["knownSubtotalUSD"], expect["knownSubtotalUSD"])
                self.assertEqual(result["totalUSD"], expect["totalUSD"])
                self.assertEqual(
                    [e["field"] for e in result["issues"]], [e["field"] for e in expect["issues"]]
                )
                self.assertTrue(
                    all(
                        e["cell"].startswith("'" + TITLES[result["id"]] + "'!D")
                        for e in result["issues"]
                    )
                )

    def test_blank_skip_and_entered_zero_needs_selection(self):
        sheets.create(self.path, ["cdc", "ibm-mq"])
        report = sheets.review(self.path)
        self.assertEqual(report["status"], "incomplete")
        self.assertEqual(report["issues"][0]["cell"], "Workloads!C10:C11")
        wb = load_workbook(self.path)
        wb["Mainframe CDC"]["D9"] = 0
        wb["Workloads"]["C11"] = "Incremental"
        wb.save(self.path)
        report = sheets.review(self.path)
        self.assertEqual(report["issues"][0]["cell"], "Workloads!C10")
        self.assertEqual(len(report["workloads"]), 1)
        self.assertIsNone(report["workloads"][0]["knownSubtotalUSD"])
        wb["Workloads"]["C10"] = "Standalone"
        wb["Workloads"]["C11"] = None
        wb.save(self.path)
        result = sheets.review(self.path)["workloads"][0]
        self.assertEqual(result["issues"][0]["cell"], "'Mainframe CDC'!D9")

    def test_cell_precision_prior_usage_and_preflight(self):
        sheets.create(self.path, ["network-security"], "incremental")
        wb = load_workbook(self.path)
        sheet = wb["Network security"]
        sheet["E6"] = "Ready to price"
        sheet["D9"] = 10.25
        sheet["D11"] = 0
        sheet["D12"] = 0
        sheet["D14"] = "Existing contract"
        wb.save(self.path)
        result = sheets.review(self.path)["workloads"][0]
        self.assertEqual([e["cell"] for e in result["issues"]], ["'Network security'!D10"])
        self.assertIsNone(result["totalUSD"])
        sheet["D10"] = 0
        wb.save(self.path)
        report = sheets.review(self.path)
        self.assertEqual(report["workloads"][0]["totalUSD"], "12.08")
        self.assertEqual(report["issues"], [])

    def test_ignore_excel_formula_cache_and_reject_changed_layout(self):
        sheets.create(self.path, ["cdc"], "incremental")
        for address, value in [("D9", "=1+1"), ("C9", "hours"), ("D10", True), ("D42", 1)]:
            with self.subTest(address=address):
                wb = load_workbook(self.path)
                wb["Mainframe CDC"][address] = value
                copy = self.path.with_name("copy.xlsx")
                wb.save(copy)
                with self.assertRaises(ValueError):
                    sheets.review(copy)

    def test_monthly_amount_is_entered_once_and_basis_is_case_insensitive(self):
        sheets.create(self.path, ["cdc"])
        wb = load_workbook(self.path)
        wb["Workloads"]["C10"] = "incremental"
        ws = wb["Mainframe CDC"]
        rule = next(r for r in ws.data_validations.dataValidation if "D12" in r.cells)
        self.assertEqual(
            (rule.type, rule.operator, rule.formula1, rule.formula2), ("whole", "between", "0", "1")
        )
        self.assertIn("AND(D12<>0,D12<>1)", ws["E12"].value)
        for row, value in enumerate([0, 0, 0, 1, 100, "Example", 0, None, "Covered"], 9):
            ws[f"D{row}"] = value
        for qty in (100, 0.5, 1):
            with self.subTest(qty=qty):
                ws["D12"] = qty
                wb.save(self.path)
                result = sheets.review(self.path)["workloads"][0]
                if qty == 1:
                    self.assertEqual(result["totalUSD"], "100.00")
                else:
                    self.assertIsNone(result["totalUSD"])
                    self.assertEqual(result["knownSubtotalUSD"], "0.00")
                    self.assertEqual([e["cell"] for e in result["issues"]], ["'Mainframe CDC'!D12"])

    def test_cli_build_estimate_and_no_overwrite(self):
        src = self.path.with_suffix(".txt")
        src.write_text("IBM MQ\nEvent Hubs + Azure Firewall\nibm-mq\n", encoding="utf-8-sig")
        args = [
            "create",
            "--services-file",
            str(src),
            "--output",
            str(self.path),
            "--basis",
            "incremental",
        ]
        with redirect_stdout(io.StringIO()):
            self.assertEqual(sheets.main(args), 0)
        self.assertEqual(load_workbook(self.path).sheetnames, ["Workloads", "IBM MQ", "TIC export"])
        published = self.path.read_bytes()
        report = self.path.with_suffix(".json")
        quote = ["estimate", str(self.path), "--output", str(report)]
        self.assertEqual(sheets.main(quote), 1)
        self.assertEqual(len(json.loads(report.read_text())["workloads"]), 2)
        for action in [args, quote]:
            with self.assertRaises(SystemExit), redirect_stderr(io.StringIO()):
                sheets.main(action)
        self.assertEqual(self.path.read_bytes(), published)

    def test_ambiguous_service_leaves_no_workbook(self):
        with redirect_stderr(io.StringIO()) as log, self.assertRaises(SystemExit):
            sheets.main(["create", "--service", "Event Hubs", "--output", str(self.path)])
        self.assertIn("tic-export", log.getvalue())
        self.assertIn("cdc", log.getvalue())
        self.assertFalse(self.path.exists())
