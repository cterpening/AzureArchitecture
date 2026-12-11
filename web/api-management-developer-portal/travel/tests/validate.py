"""Compare the deployed version route, OpenAPI contract and backend policy in both Bicep variants."""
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
        for variant in ("bicep", "AVM_Bicep"):
            target = folder / "main.json"
            subprocess.run([args.bicep, "build", str(BASE.parent / variant / "main.bicep"), "--outfile", str(target)], check=True)
            config = folder / "config.json"
            config.write_text(json.dumps(CONFIG))
            params = folder / "booking.bicepparam"
            params.write_text("using './main.json'\nparam travelBooking = loadJsonContent('./config.json')\n")
            cmd = [args.bicep, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2", "--resource-group",
                   "rg-travel", "--subscription-id", "00000000-0000-0000-0000-000000000001"]
            subprocess.run(cmd, check=True)
            snap = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snap["diagnostics"], snap["diagnostics"]
            items = {r["type"].lower(): r for r in snap["predictedResources"]}
            root = "microsoft.apimanagement/service"
            versions, api, policy = (items[root + suffix] for suffix in ("/apiversionsets", "/apis", "/apis/policies"))
            assert items[root]["identity"]["type"] == "SystemAssigned"
            assert versions["properties"]["versioningScheme"] == "Segment"
            props = api["properties"]
            assert props["apiVersionSetId"] == versions["id"] and props["apiVersion"] == "v1" and props["path"] == "travel"
            assert props["subscriptionRequired"] and props["protocols"] == ["https"]
            assert json.loads(props["value"]) == json.loads((BASE / "api.json").read_text())
            xml = ET.fromstring(policy["properties"]["value"])
            dispatch = xml.find("inbound/send-request")
            assert dispatch.get("mode") == "new" and dispatch.findtext("set-url") == CONFIG["legacyUrl"]
            assert dispatch.find("authentication-managed-identity").get("resource") == CONFIG["legacyAudience"]
            assert xml.find("inbound/validate-content/content").get("action") == "prevent"
            assert [int(node.get("code")) for node in xml.findall(".//set-status")] == [400, 502, 200]
            config.write_text(json.dumps(dict(CONFIG, legacyUrl="http://invalid.example/booking")))
            bad = subprocess.run(cmd, capture_output=True, text=True)
            evidence = bad.stdout + bad.stderr if bad.returncode else params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
            assert "Supply a fixed HTTPS SOAP endpoint" in evidence
            print(variant, "passed the version, SOAP target and authenticated policy checks.")


if __name__ == "__main__":
    main()
