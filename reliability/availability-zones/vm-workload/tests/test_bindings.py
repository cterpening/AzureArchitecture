from copy import deepcopy
import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "platform"))
from verify import LOCATIONS, verify


class PlatformBindings(unittest.TestCase):
    def setUp(self):
        self.profile = json.loads((ROOT / "profile.example.json").read_text())
        self.platform = json.loads((ROOT / "platform.example.json").read_text())
        sub = "/subscriptions/" + self.profile["workloadSubscription"]
        group = "rg-" + self.profile["name"]
        self.group = group
        self.rg = sub + "/resourceGroups/" + group
        spoke = self.rg + "/providers/Microsoft.Network/virtualNetworks/tierdemo-spoke"
        hub = self.platform["hubId"]

        def link(a, b):
            return [
                {
                    "id": a + "/virtualNetworkPeerings/remote",
                    "properties": {
                        "remoteVirtualNetwork": {"id": b},
                        "peeringState": "Connected",
                        "allowVirtualNetworkAccess": True,
                        "allowForwardedTraffic": True,
                    },
                }
            ]

        assignment = self.platform["policyAssignmentId"]
        self.inputs = [
            link(spoke, hub),
            link(hub, spoke),
            [
                {
                    "id": assignment,
                    "properties": {
                        "policyDefinitionId": LOCATIONS,
                        "parameters": {
                            "listOfAllowedLocations": {"value": ["eastus2"]}
                        },
                    },
                }
            ],
            [
                {
                    "policyAssignmentId": assignment,
                    "resourceId": self.rg
                    + "/providers/Microsoft.Compute/virtualMachineScaleSets/tierdemo-"
                    + tier,
                    "complianceState": "Compliant",
                }
                for tier in ("front", "api")
            ],
        ]

    def check(self, data):
        verify(self.profile, self.platform, self.group, *data)

    def test_shared_bindings(self):
        self.check(self.inputs)

    def test_unavailable_controls(self):
        for key in (
            "disconnected",
            "wrong-hub",
            "forwarding-off",
            "excluded",
            "missing-policy",
            "wrong-region",
            "audit-only",
            "missing-state",
            "exempt",
        ):
            with self.subTest(key=key):
                data = deepcopy(self.inputs)
                if key == "disconnected":
                    data[1][0]["properties"]["peeringState"] = "Disconnected"
                if key == "wrong-hub":
                    data[0][0]["properties"]["remoteVirtualNetwork"][
                        "id"
                    ] += "-unexpected"
                if key == "forwarding-off":
                    data[1][0]["properties"]["allowForwardedTraffic"] = False
                if key == "excluded":
                    data[2][0]["properties"]["notScopes"] = [self.rg]
                if key == "missing-policy":
                    data[2] = []
                if key == "wrong-region":
                    data[2][0]["properties"]["parameters"]["listOfAllowedLocations"][
                        "value"
                    ] = ["westus2"]
                if key == "audit-only":
                    data[2][0]["properties"]["enforcementMode"] = "DoNotEnforce"
                if key == "missing-state":
                    data[3].pop()
                if key == "exempt":
                    data[3][0]["complianceState"] = "Exempt"
                with self.assertRaises(ValueError):
                    self.check(data)


if __name__ == "__main__":
    unittest.main()
