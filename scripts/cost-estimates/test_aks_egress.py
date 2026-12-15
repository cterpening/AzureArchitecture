"""Check default AKS outbound capacity against the Terraform cluster declarations."""

import unittest
from collections import Counter

import batch
import inventory
import sizing

LB = "Starter_RegionalLoadBalancer"
IP = "Starter_PublicIPv4"
NAT = "Starter_NatGateway"


def charges(resource, resources):
    items, _ = batch.mapping(resource, resources)
    for service, fields, basis, note in items:
        if service in (LB, IP, NAT):
            yield service, fields["Quantity"], basis, note


class AKSEgressTests(unittest.TestCase):
    def test_all_aks_clusters_and_independent_network_resources(self):
        # A gateway frontend and a managed AKS egress IP have separate owners.
        defaults = {
            "ai-ml/aks-azure-ai-foundry": ["eastus2"],
            "compute/aks-baseline": ["eastus2"],
            "compute/aks-dapr-microservices": ["eastus2"],
            "compute/aks-keda-autoscaling": ["eastus2"],
            "compute/aks-microservices-service-mesh": ["eastus"],
            "compute/aks-workload-identity": ["eastus2"],
            "disaster-recovery/aks-cross-region": ["eastus2", "westus2"],
            "industry/gaming-backend": ["eastus2"],
            "networking/agic-aks": ["eastus2"],
            "networking/agic-aks/multitenant-gateway": ["eastus2"],
            "reliability/mission-critical-baseline": ["eastus", "westus2"],
            "reliability/mission-critical-web": ["eastus2", "westus2"],
            "security/defender-for-containers": ["eastus2"],
            "storage/azure-container-storage": ["eastus2"],
        }
        custom = {
            "compute/aks-baseline/firewall-egress": [IP],
            "compute/aks-secure-baseline-pci": [IP, IP],
            "networking/front-door-private-link/aks-gateway/cluster": [NAT, IP],
        }
        for case in sorted(defaults.keys() | custom.keys()):
            folder = case + "/terraform"
            resources, *_ = inventory.extract(case, folder, inventory.parse(folder))
            clusters = [r for r in resources if r["type"] == "azurerm_kubernetes_cluster"]
            with self.subTest(case=case):
                self.assertEqual(len(clusters), len(defaults[case]) if case in defaults else 1)
                if case in defaults:
                    self.assertCountEqual([r["region"] for r in clusters], defaults[case])
                for cluster in clusters:
                    entries = list(charges(cluster, resources))
                    self.assertCountEqual(
                        [service for service, *_ in entries], [LB, IP] if case in defaults else []
                    )
                    for service, hours, basis, note in entries:
                        self.assertEqual((hours, basis), (730, "capacity"))
                        row = {
                            "ServiceId": service,
                            "Quantity": hours,
                            "Notes": "Capacity. " + note,
                        }
                        for size in sizing.FACTORS:
                            self.assertEqual(sizing.resized(row, size), row)
                other = Counter(
                    service
                    for r in resources
                    if r not in clusters
                    for service, *_ in charges(r, resources)
                )
                explicit = [IP] if case == "networking/agic-aks" else custom.get(case, [])
                self.assertEqual(other, Counter(explicit))

    def test_unsupported_or_unresolved_networking_does_not_infer_defaults(self):
        base = {"type": "azurerm_kubernetes_cluster", "region": "eastus2", "count": 1, "attrs": {}}
        for change in (
            {"region": "centralus"},
            {"region": None},
            {"attrs": {"dynamic": [{"network_profile": {}}]}},
            {"attrs": {"network_profile": None}},
            {"attrs": {"network_profile": [{"outbound_type": None}]}},
            {"attrs": {"network_profile": [{"outbound_type": "managedNATGateway"}]}},
            {"attrs": {"network_profile": [{"outbound_type": "none"}]}},
            {"attrs": {"network_profile": [{"load_balancer_sku": "basic"}]}},
            {"attrs": {"network_profile": [{"ip_versions": ["IPv4", "IPv6"]}]}},
            {"attrs": {"network_profile": [{"load_balancer_profile": [{}]}]}},
            {"attrs": {"network_profile": [{"nat_gateway_profile": [{}]}]}},
            {"attrs": {"network_profile": [{"dynamic": [{"load_balancer_profile": {}}]}]}},
        ):
            with self.subTest(change=change):
                resource = dict(base, **change)
                self.assertFalse(list(charges(resource, [resource])))


if __name__ == "__main__":
    unittest.main()
