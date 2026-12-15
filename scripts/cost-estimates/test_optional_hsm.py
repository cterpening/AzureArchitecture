"""Verify the optional Managed HSM cost, including the protected deletion period."""

import unittest
from decimal import ROUND_HALF_UP, Decimal
from pathlib import Path

import calculator_coverage as checks
import independent_prices
import inventory
import sizing

CASE = "security/key-vault-managed-hsm"
FOLDER = CASE + "/terraform"
POOL = "azurerm_key_vault_managed_hardware_security_module"
RATES = Path(__file__).with_name("optional-rates.csv")


class OptionalHsmTests(unittest.TestCase):
    def test_opt_in_and_protected_pool_hours(self):
        files = inventory.parse(FOLDER)

        def accounts():
            resources = inventory.extract(CASE, FOLDER, files)[0]
            return [r for r in resources if r["type"] in {"azurerm_key_vault", POOL}]

        (vault,) = accounts()
        self.assertEqual(
            (vault["type"], vault["attrs"]["sku_name"]), ("azurerm_key_vault", "standard")
        )
        (flag,) = [
            v["deploy_managed_hsm"]
            for v in files["variables.tf"]["variable"]
            if "deploy_managed_hsm" in v
        ]
        self.assertIs(flag["default"], False)
        flag["default"] = True
        enabled = accounts()
        self.assertIn(vault, enabled)
        (pool,) = [r for r in enabled if r["type"] == POOL]
        attrs = pool["attrs"]
        self.assertEqual(
            (pool["count"], pool["region"], attrs["sku_name"]), (1, "eastus2", "Standard_B1")
        )
        self.assertIs(attrs["purge_protection_enabled"], True)
        self.assertEqual(attrs["soft_delete_retention_days"], 90)

        catalog = independent_prices.Catalog(supplemental=RATES)
        (rate,) = catalog.rates[pool["region"], "Standard B1 Instance", "1 Hour"]
        self.assertEqual(rate["productName"], "Key Vault HSM Pool")
        self.assertEqual(rate["skuName"], "Standard B1")
        self.assertEqual(rate["tierMinimumUnits"], 0)
        self.assertEqual(rate["unitPrice"], Decimal("3.20"))
        hourly = pool["count"] * rate["unitPrice"]
        monthly = hourly * 730
        deleted = hourly * 24 * attrs["soft_delete_retention_days"]
        self.assertEqual(monthly, 2336)
        self.assertEqual(deleted, 6912)

        root = inventory.ROOT / CASE
        readme = (root / "README.md").read_text(encoding="utf-8")
        self.assertIn(f"${deleted:,.2f}", readme)
        self.assertIn(f"${monthly:,.2f}", readme)
        self.assertIn(f"${hourly:.2f}", (root / "ARCHITECTURE.md").read_text(encoding="utf-8"))
        rows = checks.inventory(CASE)
        self.assertCountEqual(
            [r["ServiceId"] for r in rows], ["Security_KeyVault", "Mgmt_LogAnalytics"]
        )
        totals = []
        for size in ("S", "M", "L", "XL"):
            default = sum(catalog.monthly(sizing.resized(r, size)) for r in rows)
            total = (default + monthly).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
            totals.append(f"${total:,.2f}")
        self.assertIn("| With one Standard_B1 pool | " + " | ".join(totals) + " |", readme)


if __name__ == "__main__":
    unittest.main()
