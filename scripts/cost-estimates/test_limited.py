"""Offline checks for case-specific sizing guidance in the architecture catalog."""

import csv
import unittest
from pathlib import Path

import blocked
from limited import GUIDANCE


class LimitedGuidanceTests(unittest.TestCase):
    def test_catalog_coverage(self):
        catalog = Path(__file__).resolve().parents[2] / "catalog" / "cost-estimates.csv"
        with catalog.open(encoding="utf-8-sig", newline="") as stream:
            scopes = {row["Path"]: row["Scope"] for row in csv.DictReader(stream)}
        limited = {
            case
            for case, scope in scopes.items()
            if scope in {"Log ingestion only", "Logs or secrets only"}
        }
        self.assertTrue(limited)
        # Newly priced starters can retain their existing sizing guidance.
        self.assertFalse(limited - GUIDANCE.keys() - blocked.GUIDANCE.keys())
        self.assertFalse(GUIDANCE.keys() & blocked.GUIDANCE.keys())
        self.assertFalse(GUIDANCE.keys() - scopes.keys())

    def test_distinct_plain_paragraphs(self):
        self.assertEqual(len(set(GUIDANCE.values())), len(GUIDANCE))
        for case, text in GUIDANCE.items():
            with self.subTest(case=case):
                self.assertEqual(text, text.strip())
                self.assertTrue(text.endswith("."))
                self.assertNotRegex(text, r"[\r\n:;|]|\b(?:TODO|TBD)\b")

    def test_distinguishes_provisioned_and_optional_resources(self):
        inbound = GUIDANCE["networking/azure-private-dns-resolver"]
        self.assertIn("one inbound endpoint", inbound)
        self.assertIn("reserved space", inbound)
        self.assertIn("one outbound endpoint", GUIDANCE["networking/dns-private-resolver"])
        self.assertIn("optional Standard_B1", GUIDANCE["security/key-vault-managed-hsm"])
        self.assertIn("empty resource list", GUIDANCE["governance/azure-blueprints"])

    def test_sizing_evidence(self):
        cases = {
            "compute/azure-container-apps-jobs": ("0.5 vCPU", "1 GiB", "retries"),
            "database/azure-cosmosdb-cassandra": ("400 RU/s", "East US 2", "West US 2"),
            "storage/azure-elastic-san": ("1 TiB", "256 GiB", "base allocation"),
            "governance/waf-governance": ("Well-Architected", "90 days"),
        }
        for case, quantities in cases.items():
            with self.subTest(case=case):
                for quantity in quantities:
                    self.assertIn(quantity, GUIDANCE[case])


if __name__ == "__main__":
    unittest.main()
