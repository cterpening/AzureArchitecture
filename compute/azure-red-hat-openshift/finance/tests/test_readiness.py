import copy
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from readiness import validate


class Site(unittest.TestCase):
    def test_private_dependencies_and_route_drift(self):
        hub = "/subscriptions/hub/resourceGroups/platform/providers/Microsoft.Network/virtualNetworks/hub"
        spoke = "/subscriptions/workload/resourceGroups/aro/providers/Microsoft.Network/virtualNetworks/spoke"
        route = "/subscriptions/workload/resourceGroups/aro/providers/Microsoft.Network/routeTables/egress"
        subnets = [spoke + "/subnets/" + n for n in ("master", "worker")]
        private = [{"properties": {"privateLinkServiceConnectionState": {"status": "Approved"}}}]
        fixtures = [
            {"properties": {"provisioningState": "Succeeded", "apiserverProfile": {"visibility": "Private"}, "ingressProfiles": [{"visibility": "Private"}],
                            "clusterProfile": {"fipsValidatedModules": "Enabled"}, "networkProfile": {"outboundType": "UserDefinedRouting"},
                            "masterProfile": {"subnetId": subnets[0]}, "workerProfiles": [{"subnetId": subnets[1]}]}},
            {"id": spoke, "properties": {"subnets": [{"id": s, "properties": {"routeTable": {"id": route}}} for s in subnets]}},
            {"id": route, "properties": {"routes": [{"properties": {"addressPrefix": "0.0.0.0/0", "nextHopType": "VirtualAppliance", "nextHopIpAddress": "10.18.0.4"}}]}},
            [{"id": a + "/virtualNetworkPeerings/" + str(i), "properties": {"peeringState": "Connected", "allowForwardedTraffic": True,
              "allowVirtualNetworkAccess": True, "remoteVirtualNetwork": {"id": b}}} for i, (a, b) in enumerate(((hub, spoke), (spoke, hub)))],
            {"properties": {"ipConfigurations": [{"properties": {"privateIPAddress": "10.18.0.4", "subnet": {"id": hub + "/subnets/AzureFirewallSubnet"}}}]}},
            {"sku": {"name": "Premium"}, "properties": {"adminUserEnabled": False, "publicNetworkAccess": "Disabled", "privateEndpointConnections": private}},
            {"properties": {"sku": {"name": "premium"}, "publicNetworkAccess": "Disabled", "privateEndpointConnections": private,
                            "enablePurgeProtection": True, "enableRbacAuthorization": True}}]
        validate(*fixtures)
        for change, expected in [
            (lambda x: x[0]["properties"]["apiserverProfile"].update(visibility="Public"), "private"),
            (lambda x: x[1]["properties"]["subnets"].pop(), "subnet"),
            (lambda x: x[2]["properties"]["routes"][0]["properties"].update(nextHopIpAddress="10.18.0.7"), "actual hub firewall"),
            (lambda x: x[3].pop(), "peerings"),
            (lambda x: x[5]["properties"].update(adminUserEnabled=True), "registry"),
            (lambda x: x[6]["properties"].update(privateEndpointConnections=[]), "Key Vault")]:
            with self.subTest(failure=expected), self.assertRaisesRegex(ValueError, expected):
                wrong = copy.deepcopy(fixtures)
                change(wrong)
                validate(*wrong)


if __name__ == "__main__":
    unittest.main()
