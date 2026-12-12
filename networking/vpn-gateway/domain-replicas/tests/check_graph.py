"""Evaluate private NICs, both DNS phases, permanent zonal storage and the rejected duplicate IP."""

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
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        subprocess.run(
            [
                cli,
                "build",
                str(root / "bicep/main.bicep"),
                "--outfile",
                str(work / "main.json"),
            ],
            check=True,
        )
        sub = "00000000-0000-0000-0000-000000000001"
        params = work / "case.bicepparam"
        addresses = ["10.40.2.10", "10.40.2.11"]
        for serve, valid in [(False, True), (True, True), (True, False)]:
            inputs = {
                "subnetId": f"/subscriptions/{sub}/resourceGroups/net/providers/Microsoft.Network/virtualNetworks/hybrid/subnets/directory",
                "workspaceId": f"/subscriptions/{sub}/resourceGroups/ops/providers/Microsoft.OperationalInsights/workspaces/log",
                "adminUsername": "dcsetup",
                "adminPassword": "Synthetic-Only-Password-932!",
                "owner": "directory",
                "costCenter": "CC",
                "environment": "test",
                "addresses": addresses if valid else [addresses[0], addresses[0]],
                "forestDns": ["10.1.1.10"],
                "serveDns": serve,
            }
            (work / "inputs.json").write_text(json.dumps(inputs))
            params.write_text(
                "using './main.json'\nvar cfg=loadJsonContent('./inputs.json')\n"
                + "\n".join("param " + k + " = cfg." + k for k in inputs)
            )
            result = subprocess.run(
                [
                    cli,
                    "snapshot",
                    str(params),
                    "--mode",
                    "overwrite",
                    "--location",
                    "eastus2",
                    "--resource-group",
                    "rg-dr",
                    "--subscription-id",
                    sub,
                ],
                capture_output=True,
            )
            snap = json.loads(
                params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
            )
            if not valid:
                assert result.returncode or snap["diagnostics"]
                continue
            assert result.returncode == 0 and not snap["diagnostics"], (
                result.stderr,
                snap["diagnostics"],
            )
            resources = snap["predictedResources"]
            assert not any(
                r["type"].lower().endswith("/publicipaddresses") for r in resources
            )
            for i in range(2):
                name = "azdc" + str(i + 1)
                vm = next(r for r in resources if r["name"] == name)
                disk = next(r for r in resources if r["name"] == "ntds-" + name)
                nic = next(r for r in resources if r["name"] == "nic-" + name)
                assert vm["zones"] == disk["zones"] == [str(i + 1)]
                data = vm["properties"]["storageProfile"]["dataDisks"][0]
                assert (
                    data["caching"] == "None"
                    and data["managedDisk"]["id"] == disk["id"]
                )
                props = nic["properties"]
                assert (
                    props["ipConfigurations"][0]["properties"]["privateIPAddress"]
                    == addresses[i]
                )
                assert props["dnsSettings"]["dnsServers"] == (
                    [addresses[1 - i], addresses[i], "10.1.1.10"]
                    if serve
                    else ["10.1.1.10"]
                )
    print(
        "Both zonal controllers, private NICs, data disks and two DNS phases passed. Duplicate addresses were rejected."
    )


if __name__ == "__main__":
    main()
