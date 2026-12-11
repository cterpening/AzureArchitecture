"""Check the deployed APIM, workflow, completion subscription and scoped grants in both Bicep variants."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET


BASE = Path(__file__).resolve().parents[1]
CONFIG = json.loads((BASE / "config.example.json").read_text())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        (folder / "config.json").write_text(json.dumps(CONFIG))
        for variant in ("bicep", "AVM_Bicep"):
            target = folder / "main.json"
            subprocess.run([args.bicep, "build", str(BASE.parent / variant / "main.bicep"), "--outfile", str(target)], check=True)
            params = folder / "orders.bicepparam"
            params.write_text("using './main.json'\nparam projectName = 'audit'\nparam resourceSuffix = 'test01'\n"
                              "param enterpriseOrders = loadJsonContent('./config.json')\n")
            subprocess.run([args.bicep, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                            "--resource-group", "rg-orders", "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
            snap = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snap["diagnostics"], snap["diagnostics"]
            resources = snap["predictedResources"]
            def one(kind):
                [found] = [r for r in resources if r["type"].lower() == kind.lower()]
                return found
            api = one("Microsoft.ApiManagement/service/apis")["properties"]
            assert api["subscriptionRequired"] and api["protocols"] == ["https"]
            document = json.loads(api["value"])
            assert "/orders" in document["paths"]
            policy = ET.fromstring(one("Microsoft.ApiManagement/service/apis/policies")["properties"]["value"])
            assert policy.find("inbound/validate-content/content").get("action") == "prevent"
            dispatch = policy.find("inbound/send-request")
            broker = "https://sb-audit-dev-test01.servicebus.windows.net/orders/messages"
            assert dispatch.findtext("set-url") == broker and dispatch.findtext("set-method") == "POST"
            assert dispatch.find("authentication-managed-identity").get("resource") == "https://servicebus.azure.net/"
            assert policy.find("inbound/choose/when/return-response/set-status").get("code") == "202"
            assert policy.find("inbound/choose/otherwise/return-response/set-status").get("code") == "503"
            workflow = one("Microsoft.Logic/workflows")
            assert workflow["identity"]["type"] == "SystemAssigned"
            assert workflow["properties"]["definition"] == json.loads((BASE / "workflow.json").read_text())
            bindings = {k: v["value"] for k, v in workflow["properties"]["parameters"].items()}
            assert bindings["peekUrl"] == broker + "/head?timeout=2"
            assert bindings["backendUrl"] == CONFIG["backendUrl"] and bindings["backendAudience"] == CONFIG["backendAudience"]
            assert bindings["orderSchema"] == document["components"]["schemas"]["Order"]
            topic = one("Microsoft.EventGrid/topics")
            assert topic["identity"]["type"] == "SystemAssigned" and topic["properties"]["disableLocalAuth"]
            subscription = one("Microsoft.EventGrid/topics/eventSubscriptions")["properties"]
            assert subscription["filter"]["includedEventTypes"] == ["Enterprise.OrderCompleted"]
            delivery = subscription["deliveryWithResourceIdentity"]
            assert delivery["identity"]["type"] == "SystemAssigned" and delivery["destination"]["properties"]["resourceId"].endswith("/queues/notifications")
            grants = [g for g in resources if g["type"].lower() == "microsoft.authorization/roleassignments"]
            for scope, role in (("queues/orders","69a216fc-b8fb-44d8-bc22-1f3c2cd27a39"),("queues/orders","4f6d3b9b-027b-4f4c-9142-0e5a2a2247e0"),
                                ("queues/notifications","69a216fc-b8fb-44d8-bc22-1f3c2cd27a39"),("topics/"+CONFIG["eventTopicName"],"d5a91429-5739-47e2-a06b-3470a27159e7")):
                assert any(scope.lower() in g["id"].lower() and g["properties"]["roleDefinitionId"].endswith(role) for g in grants)
            print(variant, "passed the order integration snapshot")


if __name__ == "__main__":
    main()
