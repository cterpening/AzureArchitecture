import copy
import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from network import validate


class Network(unittest.TestCase):
    def test_vended_spoke_and_rejected_drift(self):
        settings = json.loads((ROOT / "terraform/example.tfvars.json").read_text())["settings"]
        rg = settings["integration_subnet_id"].split("/providers/")[0]
        route = rg + "/providers/Microsoft.Network/routeTables/firewall"
        agent_id = settings["endpoint_subnet_id"].rsplit("/", 1)[0] + "/agents"
        def subnet(subnet_id, provider=None):
            return {"id": subnet_id, "properties": {"delegations": [{"properties": {"serviceName": provider}}] if provider else []}}
        integration = subnet(settings["integration_subnet_id"], "Microsoft.Web/serverFarms")
        integration["properties"]["routeTable"] = {"id": route}
        agent = subnet(agent_id, "Microsoft.App/environments")
        agent["properties"]["addressPrefix"] = "10.1.0.0/25"
        sources = [
            {"id": rg + "/providers/Microsoft.CognitiveServices/accounts/foundry", "kind": "AIServices",
             "properties": {"publicNetworkAccess": "Disabled", "disableLocalAuth": True, "networkInjections": [{"subnetArmId": agent_id}]}},
            integration, subnet(settings["endpoint_subnet_id"]), agent,
            {"id": route, "properties": {"routes": [{"properties": {"addressPrefix": "0.0.0.0/0", "nextHopType": "VirtualAppliance",
                                                                    "nextHopIpAddress": "10.0.0.4"}}]}}]
        validate(settings, *sources)
        for index, changes, message in [
            (0, {"publicNetworkAccess": "Enabled"}, "private network"), (0, {"networkInjections": []}, "injected"),
            (1, {"delegations": []}, "App Service"), (2, {"delegations": agent["properties"]["delegations"]}, "undelegated"),
            (3, {"addressPrefix": "10.1.0.0/28"}, "/27"), (4, {"routes": []}, "firewall")]:
            with self.subTest(message=message), self.assertRaisesRegex(ValueError, message):
                changed = copy.deepcopy(sources)
                changed[index]["properties"].update(changes)
                validate(settings, *changed)


if __name__ == "__main__":
    unittest.main()
