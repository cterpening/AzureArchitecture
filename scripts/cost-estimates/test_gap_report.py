"""Exercise the review index with temporary comparison files."""

import csv
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

import blocked
import gap_report
import limited


def entry(case, scope, region="Unresolved", test_inputs="No"):
    return {
        "Path": case,
        "Status": "Blocked" if scope == "No priced rows" else "Partial",
        "Scope": scope,
        "Region": region,
        "TestInputs": test_inputs,
        "Details": f"{case}/examples/cost-estimate/README.md",
    }


class GapReportTests(unittest.TestCase):
    def setUp(self):
        temporary = TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.folder = Path(temporary.name)
        self.report = self.folder / "cost-blockers.md"

    def render(self, rows):
        path = self.folder / "cost-estimates.csv"
        with path.open("w", encoding="utf-8-sig", newline="") as stream:
            writer = csv.DictWriter(stream, fieldnames=rows[0].keys())
            writer.writeheader()
            writer.writerows(rows)
        gap_report.write_report(self.folder)
        return self.report.read_text(encoding="utf-8")

    def test_current_scope_controls_the_section_and_guidance(self):
        empty = "networking/network-security-module"
        spokes = "networking/virtual-wan/massive-scale/workload-spokes"
        secrets = "security/key-vault-managed-hsm"
        recovered = "networking/vpn-gateway/domain-replicas"
        job = "compute/azure-container-apps-jobs"
        rows = [
            entry(empty, "No priced rows"),
            entry(spokes, "Log ingestion only", "eastus2", "Yes"),
            entry(secrets, "Logs or secrets only"),
            entry(recovered, "Capacity + examples"),
            entry(job, "Example usage only"),
            entry("unrelated/app", "Capacity only"),
        ]
        text = self.render(rows)
        self.assertEqual(text, self.render(rows[::-1]))
        self.assertIn("lists 6 deployment scenarios", text)
        self.assertIn("unresolved region — 1", text)
        self.assertIn("[Blocked estimates](#blocked-estimates) | 1 |", text)
        self.assertIn("[Logs or secrets only](#logs-or-secrets-only) | 2 |", text)
        self.assertIn("[Broader coverage](#broader-coverage) | 2 |", text)
        self.assertIn("../scripts/cost-estimates/SIZING.md", text)
        self.assertIn("../scripts/cost-estimates/SUPPLEMENTAL.md", text)
        self.assertNotIn("unrelated/app", text)
        for row in rows[:-1]:
            self.assertEqual(text.count(f"[{row['Path']}](../{row['Details']})"), 1)
        no_rows, rest = text.split("## Logs or secrets only")
        basic, broader = rest.split("## Broader coverage")
        self.assertIn(blocked.GUIDANCE[empty], no_rows)
        self.assertIn("eastus2 (test input) | Log ingestion only", basic)
        self.assertIn(blocked.GUIDANCE[spokes], basic)
        self.assertIn(limited.GUIDANCE[secrets], basic)
        self.assertIn("| Blocked | Capacity + examples |", broader)
        self.assertIn("| Logs or secrets only | Example usage only |", broader)
        self.assertNotIn(blocked.GUIDANCE[recovered], text)
        self.assertNotIn(limited.GUIDANCE[job], text)

    def test_republication_removes_stale_instructions(self):
        case = "compute/service-fabric-managed"
        first = self.render([entry(case, "Log ingestion only")])
        self.assertIn(limited.GUIDANCE[case], first)
        updated = self.render([entry(case, "Capacity only")])
        self.assertNotIn(limited.GUIDANCE[case], updated)
        self.assertIn("| Logs or secrets only | Capacity only |", updated)
        self.assertIn("No blocked cases", updated)

    def test_incomplete_catalog_cannot_replace_report(self):
        row = entry("networking/network-security-module", "No priced rows")
        original = self.render([row])
        bad = [
            ([row, row], "Duplicate"),
            ([dict(row, Details="")], "details link"),
            ([dict(row, Status="Partial")], "Unexpected"),
            ([entry("new/case", "Log ingestion only")], "Missing sizing guidance"),
        ]
        for rows, reason in bad:
            with self.subTest(reason=reason):
                with self.assertRaisesRegex(ValueError, reason):
                    self.render(rows)
                self.assertEqual(self.report.read_text(encoding="utf-8"), original)


if __name__ == "__main__":
    unittest.main()
