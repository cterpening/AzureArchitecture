"""Evaluate staging and cutover for the two subscription-scoped Bicep roots."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

BASE = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    cfg = json.loads((BASE / "config.example.json").read_text())
    with tempfile.TemporaryDirectory() as tmp:
        td = Path(tmp)
        params = td / "scenario.bicepparam"
        for variant in ("bicep", "AVM_Bicep"):
            subprocess.run([cli, "build", str(BASE.parent / variant / "main.bicep"), "--outfile", str(td / "main.json")], check=True)
            for active in (False, True):
                (td / "cfg.json").write_text(json.dumps({**cfg, "activate": active}))
                params.write_text("using './main.json'\nparam projectName = 'filetest'\nparam environment = 'dev'\nparam privateUpload = loadJsonContent('./cfg.json')\n")
                subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                                "--subscription-id", SUB], check=True)
                snap = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
                assert not snap["diagnostics"], snap["diagnostics"]
                resources = snap["predictedResources"]
                hub = next(r for r in resources if r["type"].lower() == "microsoft.devices/iothubs")
                target = hub["properties"]["storageEndpoints"]["$default"]
                assert target["containerName"] == ("uploads" if active else "device-uploads")
                assert target.get("authenticationType", "keyBased") == ("identityBased" if active else "keyBased")
                assert hub["identity"]["type"] == "SystemAssigned" and hub["properties"]["enableFileUploadNotifications"]
                account = next(r for r in resources if r["name"] == cfg["storageName"])
                firewall = account["properties"]["networkAcls"]
                assert not firewall["ipRules"] and firewall["bypass"] == "None" and firewall["defaultAction"] == "Deny"
                assert firewall["resourceAccessRules"][0]["resourceId"].lower() == hub["id"].lower()
                pe = [r["properties"]["privateLinkServiceConnections"][0]["properties"]["groupIds"][0]
                      for r in resources if r["type"].lower() == "microsoft.network/privateendpoints"]
                assert sorted(pe) == ["blob", "iotHub"]
                gw = next(r["properties"] for r in resources if r["type"].lower() == "microsoft.network/applicationgateways")
                assert gw["httpListeners"][0]["properties"]["hostName"] == cfg["gatewayHost"]
                assert gw["backendAddressPools"][0]["properties"]["backendAddresses"][0]["fqdn"] == cfg["storageName"] + ".blob.core.windows.net"
                assert gw["backendHttpSettingsCollection"][0]["properties"]["protocol"] == "Https"
                assert gw["sslCertificates"][0]["properties"]["keyVaultSecretId"] == cfg["certificateSecretId"]
                print(f"{variant} active={active}: identity, account firewall, DNS, private endpoints and TLS ingress passed")


if __name__ == "__main__":
    main()
