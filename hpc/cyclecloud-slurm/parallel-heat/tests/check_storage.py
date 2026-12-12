"""Evaluate the native and AVM scheduler entry points with the same Azure NetApp Files export."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    root = Path(__file__).resolve().parents[2]
    sub = "00000000-0000-0000-0000-000000000001"
    pool = f"/subscriptions/{sub}/resourceGroups/storage/providers/Microsoft.NetApp/netAppAccounts/engineering/capacityPools/standard"
    subnet = f"/subscriptions/{sub}/resourceGroups/fabric/providers/Microsoft.Network/virtualNetworks/research/subnets/anf"
    settings = {
        "poolId": pool,
        "delegatedSubnet": subnet,
        "bootstrapAddress": "10.2.2.11",
        "workerCidr": "10.2.3.0/24",
        "serviceLevel": "Standard",
        "volumeName": "heat-results",
    }
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        for variant in ["bicep", "AVM_Bicep"]:
            subprocess.run(
                [
                    cli,
                    "build",
                    str(root / variant / "main.bicep"),
                    "--outfile",
                    str(work / "root.json"),
                ],
                check=True,
            )
            params = work / "case.bicepparam"
            params.write_text(
                "using './root.json'\nparam adminPassword = 'Synthetic-Only-VM-P@ssw0rd!'\nparam heatVolume = loadJsonContent('./inputs.json')\n"
            )
            for valid in (True, False):
                (work / "inputs.json").write_text(
                    json.dumps(
                        {
                            **settings,
                            "workerCidr": (
                                settings["workerCidr"] if valid else "0.0.0.0/0"
                            ),
                        }
                    )
                )
                cmd = subprocess.run(
                    [
                        cli,
                        "snapshot",
                        str(params),
                        "--mode",
                        "overwrite",
                        "--subscription-id",
                        sub,
                        "--location",
                        "eastus2",
                        "--resource-group",
                        "cluster",
                    ],
                    capture_output=True,
                    text=True,
                )
                result = json.loads(
                    params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
                )
                if not valid:
                    assert cmd.returncode or result["diagnostics"]
                    continue
                assert cmd.returncode == 0 and not result["diagnostics"], (
                    cmd.stderr,
                    result["diagnostics"],
                )
                vol = next(
                    r
                    for r in result["predictedResources"]
                    if r["type"].lower().endswith("/capacitypools/volumes")
                )
                assert vol["id"].lower() == (pool + "/volumes/heat-results").lower()
                props = vol["properties"]
                assert (
                    props["subnetId"] == subnet
                    and props["protocolTypes"] == ["NFSv4.1"]
                    and props["usageThreshold"] == 100 * 1024**3
                )
                admin, worker = props["exportPolicy"]["rules"]
                assert (
                    admin["allowedClients"] == settings["bootstrapAddress"]
                    and admin["hasRootAccess"]
                )
                assert (
                    worker["allowedClients"] == settings["workerCidr"]
                    and not worker["hasRootAccess"]
                    and worker["unixReadWrite"]
                )
    print("Both compiled volume profiles and both rejected unbounded exports passed.")


if __name__ == "__main__":
    main()
