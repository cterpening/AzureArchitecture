"""Validate NAT Gateway capacity independently of the attached IPs and subnets."""

import json
import unittest
from collections import Counter
from pathlib import Path
from tempfile import TemporaryDirectory

import batch
import inventory
import sizing


def deployment(case):
    folder = case + "/terraform" if (inventory.ROOT / case / "terraform").is_dir() else case
    resources, gaps, _, _ = inventory.extract(case, folder, inventory.parse(folder))
    return resources, [g for g in gaps if g[0].startswith("azurerm_nat_gateway.")]


class NatGatewayTests(unittest.TestCase):
    def test_each_declared_gateway_in_its_deployment_region(self):
        for case, east, west in (
            ("compute/azure-virtual-desktop/windows-365", 1, 0),
            ("networking/front-door-private-link/aks-gateway/cluster", 1, 0),
            ("networking/nat-gateway-secure-egress", 1, 0),
            ("networking/private-endpoint-hub/cross-tenant-app", 1, 0),
            ("networking/virtual-wan/department-routing", 2, 0),
            ("networking/virtual-wan/massive-scale", 2, 2),
            ("governance/azure-sandbox", 0, 0),
            ("web/azure-app-service-environment/enterprise-workload", 0, 0),
        ):
            with self.subTest(case=case):
                rows, gaps = deployment(case)
                self.assertFalse(gaps)
                billed = Counter()
                for resource in rows:
                    if "nat_gateway" not in resource["type"]:
                        continue
                    prices, issues = batch.mapping(resource, rows)
                    if resource["type"] != "azurerm_nat_gateway":
                        self.assertFalse(prices)
                        continue
                    ((service, inputs, basis, _),) = prices
                    self.assertEqual(service, "Starter_NatGateway")
                    self.assertEqual((inputs, basis), ({"Quantity": 730}, "capacity"))
                    billed[resource["region"]] += 1
                    for item in ("return GB", "bandwidth", "public IP"):
                        self.assertIn(item, " ".join(issues))
                self.assertEqual(billed, Counter(eastus2=east, westus2=west))

    def test_unreviewed_inputs_withhold_hours(self):
        base = {
            "type": "azurerm_nat_gateway",
            "attrs": {"sku_name": "Standard"},
            "count": 1,
            "region": "eastus2",
        }
        self.assertEqual(batch.mapping(dict(base, count=0), []), ([], []))
        for change in (
            {"region": None},
            {"region": "usgovvirginia"},
            {"attrs": {}},
            {"attrs": {"sku_name": "StandardV2"}},
            {"count": None},
            {"count": -1},
            {"count": 1.5},
            {"count": True},
        ):
            with self.subTest(change=change):
                prices, issues = batch.mapping({**base, **change}, [])
                self.assertFalse(prices)
                self.assertIn("NAT Gateway", " ".join(issues))

    def test_only_the_hourly_global_schedule_prices_multiple_gateways(self):
        gateway = {
            "type": "azurerm_nat_gateway",
            "attrs": {"sku_name": "Standard"},
            "count": 2,
            "region": "westus2",
        }
        ((service, inputs, basis, note),), _ = batch.mapping(gateway, [])
        row = dict(
            ServiceId=service,
            ScenarioName="test",
            ResourceId="test/nat",
            Currency="USD",
            Region=gateway["region"],
            Notes=basis.title() + ". " + note,
            **inputs,
        )
        for size in sizing.FACTORS:
            self.assertEqual(sizing.resized(row, size)["Quantity"], 1460)
        rate = {
            "serviceName": "NAT Gateway",
            "productName": "NAT Gateway",
            "skuName": "Standard",
            "meterName": "Standard Gateway",
            "armRegionName": "Global",
            "type": "Consumption",
            "currencyCode": "USD",
            "unitOfMeasure": "1 Hour",
            "unitPrice": 0.1,
            "tierMinimumUnits": 0,
            "meterId": "hourly",
        }
        with TemporaryDirectory() as tmp:
            catalog = Path(tmp) / "catalog.json"
            catalog.write_text(
                json.dumps(
                    [
                        dict(rate, meterId="regional", armRegionName="westus2", unitPrice=0.2),
                        dict(
                            rate,
                            meterId="data",
                            meterName="Standard Data Processed",
                            unitOfMeasure="1 GB",
                            unitPrice=0.3,
                        ),
                        rate,
                    ]
                ),
                encoding="utf-8",
            )
            path = batch.price({"test": {"records": [{"data": row}]}}, tmp, catalog)
            (result,) = json.loads(path.read_text(encoding="utf-8"))["rows"]
        self.assertEqual(result["region"], "westus2")
        self.assertEqual(result["status"], "priced")
        self.assertEqual(result["totalMonthlyCost"], 146)
        self.assertEqual(result["components"][0]["pricingRegion"].lower(), "global")


if __name__ == "__main__":
    unittest.main()
