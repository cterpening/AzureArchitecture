"""Check scope, freshness, exemption handling and recovery in an exported Policy Insights report."""

import copy
from datetime import timedelta
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from evidence import CONTROLS, assess, instant

GROUP = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/pilot"
NOW = instant("2026-12-11T19:00:00Z")
TYPES = ["Microsoft.Compute/virtualMachines", "Microsoft.Storage/storageAccounts"]
INVENTORY = [{"id": GROUP + "/providers/" + t + "/pilot", "type": t} for t in TYPES]


def snapshot():
    return [
        {
            "resourceId": r["id"].upper(),
            "policyAssignmentId": GROUP
            + "/providers/Microsoft.Authorization/policyAssignments/baseline-"
            + c["key"],
            "policyDefinitionId": "/providers/Microsoft.Authorization/policyDefinitions/"
            + c["definitionId"],
            "policyDefinitionVersion": c["reviewedVersion"],
            "complianceState": "Compliant",
            "timestamp": "2026-12-11T18:00:00Z",
        }
        for r in INVENTORY
        for c in CONTROLS
        if r["type"] in c["resourceTypes"]
    ]


class Evidence(unittest.TestCase):
    def run_report(self, rows, inventory=INVENTORY):
        return assess(GROUP, inventory, rows, NOW, timedelta(hours=48))

    def test_complete(self):
        rows = snapshot()
        rows.append(
            dict(
                rows[0],
                policyAssignmentId=rows[0]["policyAssignmentId"].replace(
                    "pilot", "other"
                ),
                complianceState="Exempt",
            )
        )
        result = self.run_report(rows)
        self.assertTrue(result["passed"])
        self.assertEqual(result["counts"], {"Compliant": 8})

    def test_mixed_outcomes_and_rescan(self):
        rows = snapshot()
        rows[0]["complianceState"] = "NonCompliant"
        rows[1]["complianceState"] = "Exempt"
        rows[2]["timestamp"] = "2026-12-01T18:00:00Z"
        rows.pop()
        report = self.run_report(rows)
        self.assertEqual(
            report["counts"],
            {"Compliant": 4, "NonCompliant": 1, "Exempt": 1, "Stale": 1, "Missing": 1},
        )
        self.assertFalse(report["passed"])
        new = [dict(r, timestamp="2026-12-11T18:58:00Z") for r in snapshot()]
        self.assertTrue(self.run_report(rows + new)["passed"])

    def test_conflicting_policies_and_future_results(self):
        rows = snapshot()
        rows.append(dict(rows[0], complianceState="NonCompliant"))
        rows[1]["policyDefinitionId"] += "other"
        rows[2]["policyDefinitionVersion"] = "99.0.0"
        rows[3]["timestamp"] = "2026-12-12T18:00:00Z"
        self.assertEqual(
            self.run_report(rows)["counts"],
            {
                "Compliant": 4,
                "Conflicting": 1,
                "DefinitionMismatch": 2,
                "FutureTimestamp": 1,
            },
        )

    def test_patch_rollout_and_unversioned_state(self):
        rows = snapshot()
        rows[0]["policyDefinitionVersion"] = (
            rows[0]["policyDefinitionVersion"].rsplit(".", 1)[0] + ".99"
        )
        self.assertTrue(self.run_report(rows)["passed"])
        del rows[0]["policyDefinitionVersion"]
        self.assertEqual(self.run_report(rows)["counts"]["VersionMissing"], 1)

    def test_inventory_boundary(self):
        other = copy.deepcopy(INVENTORY)
        other[0]["id"] = other[0]["id"].replace(
            "/pilot/providers/", "/other/providers/"
        )
        for inventory in (other, INVENTORY[:1], INVENTORY + INVENTORY):
            with self.assertRaises(ValueError):
                self.run_report([], inventory)


if __name__ == "__main__":
    unittest.main()
