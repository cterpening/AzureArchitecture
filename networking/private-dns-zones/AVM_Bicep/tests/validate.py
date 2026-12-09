"""Compare the original and published-module DNS deployments using local Bicep snapshots."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def snapshot(cli, directory, variant, parameters):
    shutil.copyfile(ROOT / variant / "main.bicep", directory / "main.bicep")
    params = directory / "case.bicepparam"
    params.write_text("using './main.bicep'\n" + parameters, encoding="utf-8")
    run = subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite",
                          "--subscription-id", "00000000-0000-0000-0000-000000000001",
                          "--resource-group", "rg-dns-test", "--location", "eastus2"],
                         capture_output=True, text=True)
    if run.returncode or (variant == "AVM_Bicep" and "Warning " in run.stderr):
        raise AssertionError(run.stderr or run.stdout)
    plan = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
    if plan["diagnostics"]:
        raise AssertionError(plan["diagnostics"])
    resources = {}
    for item in plan["predictedResources"]:
        properties = dict(item.get("properties", {}))
        if item["type"].endswith("/virtualNetworkLinks") and properties.get("resolutionPolicy") is None:
            # Both an omitted policy and the AVM's null select Azure's default.
            properties["resolutionPolicy"] = "Default"
        resources[item["id"]] = (item.get("location"), item.get("tags"), properties)
    return resources, plan["outputs"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as temp:
        directory = Path(temp)
        for name, parameters, zone_count in [
            ("defaults", "", 5),
            ("custom", "param privateDnsZones = ['corp.example']\nparam workload = 'app'\n", 1),
            ("empty", "param privateDnsZones = []\n", 0),
        ]:
            expected = snapshot(cli, directory, "bicep", parameters)
            actual = snapshot(cli, directory, "AVM_Bicep", parameters)
            assert actual[0].keys() == expected[0].keys(), f"{name}: resource IDs differ"
            for key, resource in expected[0].items():
                assert actual[0][key] == resource, f"{name}: {key} differs: {actual[0][key]} != {resource}"
            assert actual[1] == expected[1], f"{name}: deployment outputs differ"
            assert sum("/virtualNetworkLinks/" in key for key in actual[0]) == 2 * zone_count
            print(f"{name}: {zone_count} zones and {2 * zone_count} links match the original")


if __name__ == "__main__":
    main()
