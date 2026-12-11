"""Inspect evaluated Bicep resources for the baseline and opt-in retail path in both variants."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    root = Path(__file__).resolve().parents[1]
    producer = "00000000-0000-0000-0000-000000000011"
    with tempfile.TemporaryDirectory() as directory:
        folder = Path(directory)
        for variant in ["bicep", "AVM_Bicep"]:
            subprocess.run([cli, "build", str(root / variant / "main.bicep"), "--outfile", str(folder / "main.json")], check=True)
            for enabled in [False, True]:
                params = folder / "retail.bicepparam"
                settings = "using './main.json'\n"
                if enabled:
                    settings += "param retailServiceBus = { namespaceName: 'sb-demo', producerId: '" + producer + "' }\n"
                params.write_text(settings)
                subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                                "--resource-group", "rg-retail", "--subscription-id", "00000000-0000-0000-0000-000000000003",
                                "--tenant-id", "00000000-0000-0000-0000-000000000004"], check=True)
                snap = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
                assert not snap["diagnostics"], snap["diagnostics"]
                resources = snap["predictedResources"]
                bus = {r["type"].lower(): r for r in resources if r["type"].lower().startswith("microsoft.servicebus/")}
                if not enabled:
                    assert not bus
                    continue
                ns = bus["microsoft.servicebus/namespaces"]
                assert ns["name"] == "sb-demo" and ns["properties"]["minimumTlsVersion"] == "1.2"
                topic = bus["microsoft.servicebus/namespaces/topics"]
                assert topic["id"].endswith("/topics/retail-events") and not topic["properties"]["requiresDuplicateDetection"]
                sub = bus["microsoft.servicebus/namespaces/topics/subscriptions"]
                assert sub["id"] == topic["id"] + "/subscriptions/fabric-inventory"
                assert sub["properties"]["deadLetteringOnMessageExpiration"]
                assert bus["microsoft.servicebus/namespaces/authorizationrules"]["properties"]["rights"] == ["Listen"]
                role = next(r for r in resources if r["type"].lower().endswith("/roleassignments")
                            and r["properties"]["principalId"] == producer)
                assert role["id"].startswith(topic["id"] + "/")
                assert role["properties"]["roleDefinitionId"].endswith("69a216fc-b8fb-44d8-bc22-1f3c2cd27a39")
            print(variant, "baseline and retail resource contracts passed")


if __name__ == "__main__":
    main()
