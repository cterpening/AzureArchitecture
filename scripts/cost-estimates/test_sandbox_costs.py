"""Check the sandbox alternatives against the Terraform plan fixtures and decimal rates."""

import unittest
from decimal import Decimal as D
from pathlib import Path
from unittest.mock import patch

import sandbox_costs as sandbox


class SandboxTests(unittest.TestCase):
    def test_mock_plan_capacity_and_both_ends_of_the_peering(self):
        staged = {"bastion_host.shared": "211.70", "public_ip.bastion": "3.65"}
        jump = {**staged, "linux_virtual_machine.jump": "70.08"}
        workload = {
            **jump,
            "nat_gateway.workload": "32.85",
            "public_ip.egress": "3.65",
            "managed_disk.data": "4.8001",
        }
        for profile, charges in (
            ("staged_management", staged),
            ("private_jump", jump),
            ("linux_workload", workload),
        ):
            amounts = []
            for size, scale in (("S", D("0.25")), ("M", 1), ("L", 4), ("XL", 10)):
                with self.subTest(profile=profile, size=size):
                    result = sandbox.estimate(profile, size)
                    amounts.append(result["roundedMonthlyUSD"])
                    allocated = sum(map(D, charges.values()))
                    logs = max(0, 10 * scale - 5) * D("2.76")
                    endpoint = 2 * scale * D("0.01")
                    expected = {
                        **{k: D(v) for k, v in charges.items()},
                        "virtual_network_peering.shared_to_app": endpoint,
                        "virtual_network_peering.app_to_shared": endpoint,
                        "log_analytics_workspace.sandbox": logs,
                    }
                    self.assertEqual(result["allocatedMonthlyUSD"], allocated)
                    self.assertEqual(result["partialMonthlyUSD"], allocated + logs + 2 * endpoint)
                    self.assertCountEqual(
                        [(i["resource"], i["monthlyUSD"]) for i in result["items"]],
                        [("azurerm_" + k, v) for k, v in expected.items()],
                    )
            cells = " | ".join(f"{d:.2f}" for d in [sum(map(D, charges.values())), *amounts])
            self.assertIn(
                f"| `{profile}` | {cells} |",
                Path(__file__).with_name("SANDBOX.md").read_text(encoding="utf-8"),
            )

    def test_deallocation_only_reduces_vm_hours(self):
        for hours in ("0", "160", "160.5", "730"):
            result = sandbox.estimate("linux_workload", vm_hours=hours)
            fixed = D("211.70") + 2 * D("3.65") + D("32.85") + D("4.8001")
            self.assertEqual(result["allocatedMonthlyUSD"], fixed + D(hours) * D("0.096"))
        self.assertEqual(
            sandbox.estimate("private_jump", vm_hours="0")["roundedMonthlyUSD"],
            D("229.19"),
        )

    def test_reject_unsupported_cases_and_invalid_hours(self):
        for hours in ("-1", "730.1", "1e2", "NaN", "Infinity", ""):
            with self.assertRaises(ValueError):
                sandbox.estimate("private_jump", vm_hours=hours)
        with self.assertRaises(ValueError):
            sandbox.estimate("staged_management", vm_hours="160")
        with self.assertRaises(ValueError):
            sandbox.estimate("reject_workload_without_vm")

    def test_changed_plan_and_gateway_require_review(self):
        with (
            patch.object(sandbox, "_flags", return_value={"bastion": True}),
            self.assertRaisesRegex(ValueError, "resource counts"),
        ):
            sandbox.estimate("linux_workload")
        files = sandbox.inventory.parse(sandbox.FOLDER)
        for block in files["main.tf"]["resource"]:
            if "azurerm_bastion_host" in block:
                block["azurerm_bastion_host"]["shared"]["scale_units"] = 3
        with (
            patch.object(sandbox.inventory, "parse", return_value=files),
            self.assertRaisesRegex(ValueError, "two included"),
        ):
            sandbox.estimate("staged_management")


if __name__ == "__main__":
    unittest.main()
