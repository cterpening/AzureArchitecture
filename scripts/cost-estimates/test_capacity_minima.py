"""Check gateway reservations and Premium registry replica days against reviewed HCL."""

import unittest
from typing import ClassVar

import batch
import inventory
import sizing


def workload(case, kind):
    folder = case + "/terraform"
    resources, _, _, _ = inventory.extract(case, folder, inventory.parse(folder))
    (resource,) = (r for r in resources if r["type"] == kind)
    return resource


class GatewayTests(unittest.TestCase):
    kind = "azurerm_application_gateway"
    sku: ClassVar = {"name": "WAF_v2", "tier": "WAF_v2"}

    def test_native_gateways_keep_one_fee_and_a_separate_capacity_floor(self):
        for case in (
            "industry/sap-on-azure/internet-connectivity",
            "integration/api-gateway-application-gateway",
            "networking/agic-aks",
            "networking/apim-internal-vnet/protected-api",
            "networking/application-gateway-v2",
            "networking/front-door-private-link/mission-critical-http/regional",
            "web/app-gateway-waf-v2",
            "web/azure-app-service-environment/enterprise-workload",
        ):
            with self.subTest(case=case):
                resource = workload(case, self.kind)
                (fee, floor), gaps = batch.mapping(resource, [resource])
                self.assertEqual(
                    fee[:3], ("Starter_ApplicationGatewayWAFv2", {"Quantity": 730}, "capacity")
                )
                self.assertEqual(
                    floor[:3], ("Starter_WAFv2ReservedCapacity", {"Quantity": 14600}, "capacity")
                )
                self.assertIn("above the reserved minimum", " ".join(gaps))
                for item in (fee, floor):
                    row = dict(ServiceId=item[0], Notes="Capacity. " + item[3], **item[1])
                    for size in sizing.FACTORS:
                        self.assertEqual(sizing.resized(row, size)["Quantity"], row["Quantity"])

    def test_manual_or_minimum_multiplies_by_count_but_maximum_does_not(self):
        for attrs in (
            {"sku": [dict(self.sku, capacity=3)]},
            {
                "sku": [self.sku],
                "autoscale_configuration": [{"min_capacity": 3, "max_capacity": 9}],
            },
        ):
            row = {"type": self.kind, "count": 2, "attrs": attrs, "region": "eastus"}
            charges, _ = batch.mapping(row, [])
            self.assertEqual([x[1]["Quantity"] for x in charges], [1460, 43800])
            self.assertEqual(batch.mapping(dict(row, count=0), []), ([], []))
            for bad in (True, None, -1):
                self.assertFalse(batch.mapping(dict(row, count=bad), [])[0])

    def test_only_fee_for_zero_or_unconfirmed_capacity(self):
        for attrs in (
            {"sku": [self.sku]},
            *({"sku": [dict(self.sku, capacity=x)]} for x in (True, None, 0, -1, 1.5, "2", 126)),
            {"sku": [dict(self.sku, capacity=2)], "autoscale_configuration": [{"min_capacity": 2}]},
            *(
                {"sku": [self.sku], "autoscale_configuration": blocks}
                for blocks in (
                    [],
                    [None],
                    [{"min_capacity": 0}],
                    [{"min_capacity": None}],
                    [{"min_capacity": 3, "max_capacity": 2}],
                    [{"min_capacity": 2}, {"min_capacity": 1}],
                )
            ),
        ):
            with self.subTest(attrs=attrs):
                row = {"type": self.kind, "count": 1, "attrs": attrs, "region": "eastus2"}
                (fee,), gaps = batch.mapping(row, [])
                self.assertEqual(fee[:2], ("Starter_ApplicationGatewayWAFv2", {"Quantity": 730}))
                self.assertTrue(gaps)
        other = {"sku": [{"name": "Standard_v2", "tier": "Standard_v2", "capacity": 2}]}
        self.assertFalse(batch.mapping(dict(row, attrs=other), [])[0])


class RegistryTests(unittest.TestCase):
    kind = "azurerm_container_registry"

    def test_registry_primary_and_declared_replicas(self):
        for case, regions in (
            ("devops/acr-premium", ["westus2", "northeurope"]),
            ("devops/container-registry-geo-replication", ["westus2", "westeurope"]),
            ("disaster-recovery/aks-cross-region", ["westus2"]),
            ("compute/aks-baseline", []),
        ):
            with self.subTest(case=case):
                resource = workload(case, self.kind)
                (primary, *replicas), gaps = batch.mapping(resource, [resource])
                self.assertEqual(primary[1]["RegistryUnitDays"], 365 / 12)
                self.assertNotIn("ReplicationUnitDays", primary[1])
                self.assertEqual([x[1]["Region"] for x in replicas], regions)
                for service, fields, basis, _ in replicas:
                    self.assertEqual((service, basis), ("Containers_ACR", "capacity"))
                    self.assertEqual(fields["SkuOrTier"], "Premium")
                    self.assertEqual(fields["RegistryUnitDays"], 0)
                    self.assertEqual(fields["ReplicationUnitDays"], 365 / 12)
                    self.assertIn("replica storage", " ".join(gaps))

    def test_invalid_replica_lists_leave_only_the_primary(self):
        for tier, regions in (
            ("Standard", ["westus2"]),
            ("Premium", ["westus2", None]),
            ("Premium", ["westus2", "West US 2"]),
            ("Premium", ["eastus2"]),
            ("Premium", ["unknown"]),
            ("Premium", ["usgovvirginia"]),
        ):
            with self.subTest(tier=tier, regions=regions):
                attrs = {"sku": tier, "georeplications": [{"location": x} for x in regions]}
                row = {"type": self.kind, "count": 2, "attrs": attrs, "region": "eastus2"}
                (primary,), gaps = batch.mapping(row, [])
                self.assertEqual(primary[1]["RegistryUnitDays"], 2 * 365 / 12)
                self.assertIn("geo-replicas", " ".join(gaps))
                self.assertEqual(batch.mapping(dict(row, count=0), []), ([], []))

    def test_dynamic_loop_must_assign_the_iteration_value_directly(self):
        case = "devops/acr-premium"
        folder = case + "/terraform"
        files = inventory.parse(folder)
        registry = next(r[self.kind]["main"] for r in files["acr.tf"]["resource"] if self.kind in r)
        block = registry["dynamic"][0]["georeplications"]
        block["content"][0]["location"] = "${georeplications.key}"
        resources, _, _, _ = inventory.extract(case, folder, files)
        row = next(r for r in resources if r["type"] == self.kind)
        (primary,), gaps = batch.mapping(row, resources)
        self.assertNotIn("ReplicationUnitDays", primary[1])
        self.assertIn("geo-replicas", " ".join(gaps))


if __name__ == "__main__":
    unittest.main()
