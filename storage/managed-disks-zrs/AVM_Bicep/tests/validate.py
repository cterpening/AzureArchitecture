"""Compare the original and AVM disk deployments using local Bicep snapshots."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]


def snapshot(cli, directory, template, parameters):
    shutil.copyfile(template, directory / "main.bicep")
    assignments = ["using './main.bicep'"]
    for name, value in parameters.items():
        literal = json.dumps(value) if isinstance(value, bool) else repr(value)
        assignments.append(f"param {name} = {literal}")
    (directory / "sample.bicepparam").write_text("\n".join(assignments), encoding="utf-8")
    subprocess.run([
        cli, "snapshot", "sample.bicepparam", "--mode", "overwrite",
        "--subscription-id", "00000000-0000-0000-0000-000000000001",
        "--resource-group", "rg-zrs-test", "--location", "eastus2", "--deployment-name", "local-zrs-test",
    ], cwd=directory, check=True)
    result = json.loads((directory / "sample.snapshot.json").read_text(encoding="utf-8-sig"))
    if result["diagnostics"]:
        raise ValueError(result["diagnostics"])
    return result["predictedResources"]


def disk_contract(resources):
    disks = {}
    for resource in resources:
        if resource["type"] != "Microsoft.Compute/disks":
            raise ValueError(f"Unexpected workload resource {resource['type']}")
        props = resource["properties"]
        disks[resource["id"]] = (
            resource["name"], resource["location"], resource["tags"], resource["sku"],
            resource.get("zones"), props["diskSizeGB"], props["creationData"]["createOption"],
        )
    return disks


def check_telemetry_wiring(cli, directory):
    # Snapshots flatten nested deployments, including empty usage-telemetry
    # deployments. Verify the switch on the compiled module and its deployment.
    subprocess.run([cli, "build", "main.bicep"], cwd=directory, check=True)
    template = json.loads((directory / "main.json").read_text(encoding="utf-8-sig"))
    module, = template["resources"]
    if template["parameters"]["enableAvmTelemetry"]["defaultValue"] is not False:
        raise ValueError("Disk AVM telemetry must default off")
    if module["properties"]["parameters"]["enableTelemetry"]["value"] != "[parameters('enableAvmTelemetry')]":
        raise ValueError("Disk module must receive the requested telemetry setting")
    nested = module["properties"]["template"]["resources"]
    resources = nested.values() if isinstance(nested, dict) else nested
    telemetry, = (r for r in resources if r["type"] == "Microsoft.Resources/deployments")
    if telemetry.get("condition") != "[parameters('enableTelemetry')]":
        raise ValueError("AVM telemetry deployment must be conditional")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory(prefix="avm-zrs-bicep-") as temp:
        directory = Path(temp)
        for label, parameters in [
            ("default", {}),
            ("custom", {"environment": "stage", "location": "westeurope", "owner": "storage-team"}),
        ]:
            original = snapshot(cli, directory, ROOT.parent / "bicep" / "main.bicep", parameters)
            avm_parameters = {**parameters, "enableAvmTelemetry": True} if label == "custom" else parameters
            avm = snapshot(cli, directory, ROOT / "main.bicep", avm_parameters)
            if len(avm) != 2 or disk_contract(avm) != disk_contract(original):
                raise ValueError(f"{label}: disk IDs, sizes, SKU, scope, region, zones, tags or creation option differ")
            for disk in avm:
                props = disk["properties"]
                if (props["networkAccessPolicy"], props["publicNetworkAccess"]) != ("AllowAll", "Enabled"):
                    raise ValueError("AVM disk export settings differ from the starter's defaults")
            print(f"{label}: original and AVM disk snapshots match")
        check_telemetry_wiring(cli, directory)
        print("AVM usage telemetry defaults off and reaches the published module's deployment condition.")


if __name__ == "__main__":
    main()
