"""Compare the published Excel table with its CSV using the public runner."""

import unittest
from datetime import date
from decimal import Decimal
from xml.etree import ElementTree
from zipfile import ZipFile

import calculator_coverage as checks
import publish

# The Excel table starts at B9 and groups capacity and subtotal columns together.
COLUMNS = (
    "Path Status Scope Kind TestInputs Region CapacityDay CapacityMonth CapacityYear "
    "PricedSubtotalDay PricedSubtotalMonth PricedSubtotalYear PricedRows Currency "
    "Snapshot Services Details"
).split()
NS = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"


def cell_value(cell, strings):
    kind = cell.get("t", "n")
    if kind == "inlineStr":
        return "".join(cell.find(NS + "is").itertext())
    value = cell.findtext(NS + "v")
    if value is None:
        return None
    if kind == "s":
        return strings[int(value)]
    if kind != "n":
        raise ValueError(f"Unexpected cell type {kind} at {cell.get('r')}")
    return Decimal(value)


class ComparisonWorkbookTests(unittest.TestCase):
    def test_every_deployment_matches_the_csv_including_unpriced_blanks(self):
        cases = checks.read_csv(publish.CAT / "cost-estimates.csv")
        self.assertCountEqual(cases[0], COLUMNS)
        with ZipFile(publish.CAT / "cost-estimates.xlsx") as workbook:
            table = ElementTree.fromstring(workbook.read("xl/tables/table1.xml"))
            self.assertEqual(table.get("ref"), f"B9:R{9 + len(cases)}")
            strings = (
                [
                    "".join(item.itertext())
                    for item in ElementTree.fromstring(workbook.read("xl/sharedStrings.xml"))
                ]
                if "xl/sharedStrings.xml" in workbook.namelist()
                else []
            )
            sheet = ElementTree.fromstring(workbook.read("xl/worksheets/sheet1.xml"))
        values = {c.get("r"): cell_value(c, strings) for c in sheet.iter(NS + "c")}
        for row, case in enumerate(cases, 10):
            for col, key in zip("BCDEFGHIJKLMNOPQR", COLUMNS, strict=True):
                address = f"{col}{row}"
                actual, expected = values.get(address), case[key]
                with self.subTest(path=case["Path"], field=key, cell=address):
                    if not expected:
                        self.assertIsNone(actual)
                    elif key == "Snapshot":
                        serial = (date.fromisoformat(expected) - date(1899, 12, 30)).days
                        self.assertEqual(actual, serial)
                    elif key.startswith(("Capacity", "PricedSubtotal")):
                        # Allow Excel's binary floating-point noise below the smallest USD unit.
                        self.assertIsInstance(actual, Decimal)
                        self.assertAlmostEqual(actual, Decimal(expected), delta=Decimal("1e-9"))
                    elif key == "PricedRows":
                        self.assertEqual(actual, int(expected))
                    else:
                        self.assertEqual(actual, expected)
