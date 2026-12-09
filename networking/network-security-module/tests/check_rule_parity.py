"""Compare Bicep snapshots and Terraform's native mock plans for all NSG rules."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


MODULE = Path(__file__).resolve().parents[1]
RULE_FIELDS = {
    "protocol": "protocol", "sourcePortRange": "source_port_range", "destinationPortRange": "destination_port_range",
    "sourceAddressPrefix": "source_address_prefix", "destinationAddressPrefix": "destination_address_prefix",
    "access": "access", "priority": "priority", "direction": "direction",
}
CASES = {
    "default_tiers": "",
    "private_web_and_monitoring": "param allowInternetToWeb = false\nparam managementSourceIp = '192.0.2.8/32'",
}


def bicep_rules(cli, work, overrides):
    params = work / "case.bicepparam"
    params.write_text("using './main.bicep'\nparam vnetName = 'vnet-test'\nparam createdDate = '2026-12-08'\n"
                      + overrides + "\n", encoding="utf-8")
    subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus", "--resource-group",
                    "test", "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
    resources = json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]
    return {(r["name"], rule["name"]): {field: rule["properties"][field] for field in RULE_FIELDS}
            for r in resources if r["type"] == "Microsoft.Network/networkSecurityGroups"
            for rule in r["properties"]["securityRules"]}


def terraform_rules(plan):
    groups = [r["change"]["after"] for r in plan["resource_changes"] if r["type"] == "azurerm_network_security_group"]
    return {(g["name"], rule["name"]): {k: rule[v] for k, v in RULE_FIELDS.items()}
            for g in groups for rule in g["security_rule"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--terraform", default="terraform")
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--plugin-dir", type=Path, required=True)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        for file in (MODULE / "terraform").glob("*.tf"):
            shutil.copyfile(file, work / file.name)
        (work / "tests").mkdir()
        shutil.copyfile(MODULE / "terraform/tests/network.tftest.hcl", work / "tests/network.tftest.hcl")
        shutil.copyfile(MODULE / "bicep/main.bicep", work / "main.bicep")
        subprocess.run([args.terraform, "init", "-input=false", "-backend=false",
                        f"-plugin-dir={args.plugin_dir.resolve(strict=True)}"], cwd=work, check=True, stdout=subprocess.DEVNULL)
        events = subprocess.check_output([args.terraform, "test", "-verbose", "-json"], cwd=work)
        plans = {event["@testrun"]: event["test_plan"] for event in map(json.loads, events.splitlines()) if "test_plan" in event}
        for case, overrides in CASES.items():
            expected = bicep_rules(args.bicep, work, overrides)
            actual = terraform_rules(plans[case])
            for key in sorted(expected.keys() | actual.keys()):
                if expected.get(key) != actual.get(key):
                    raise ValueError(f"{case} {key}: Bicep={expected.get(key)} Terraform={actual.get(key)}")
            if len(actual) != 22:
                raise ValueError(f"{case} expected 22 tier rules, found {len(actual)}")
            print(f"{case}: 22 tier rules match for ports, prefixes, direction, protocol, priority and access.")


if __name__ == "__main__":
    main()
