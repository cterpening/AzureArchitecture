"""Evaluate opt-in image policies and apply the emitted rule to VM request fixtures."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


STARTER = Path(__file__).resolve().parents[2]
SUB = "00000000-0000-4000-8000-000000000001"
RG_ID = f"/subscriptions/{SUB}/resourceGroups/rg-image"
IMAGE = f"{RG_ID}/providers/Microsoft.Compute/galleries/sigimgbuilderdev/images/ubuntu-22-04-lts"
FIELDS = {
    "type": ("type",),
    "Microsoft.Compute/imageId": ("properties", "storageProfile", "imageReference", "id"),
    "Microsoft.Compute/virtualMachines/storageProfile.osDisk.createOption": ("properties", "storageProfile", "osDisk", "createOption"),
}


def matches(condition, subject, values):
    if "allOf" in condition:
        return all(matches(child, subject, values) for child in condition["allOf"])
    if "anyOf" in condition:
        return any(matches(child, subject, values) for child in condition["anyOf"])
    actual = subject
    for key in FIELDS[condition["field"]]:
        actual = actual.get(key) if isinstance(actual, dict) else None
    if "exists" in condition:
        return (actual is not None) == (condition["exists"] == "true")
    if "notEquals" in condition:
        return str(actual).casefold() != condition["notEquals"].casefold()
    if "equals" in condition:
        return str(actual).casefold() == condition["equals"].casefold()
    assert condition["notIn"] == "[parameters('allowedImageIds')]"
    return str(actual).casefold() not in {item.casefold() for item in values}


def check_fixtures(rule, values):
    version = f"{IMAGE}/versions/1.2.3"
    assert rule["then"] == {"effect": "[parameters('effect')]"}
    cases = [
        ({"id": version}, "FromImage", False),
        ({"id": version.upper()}, "FromImage", False),
        ({"id": f"{IMAGE}/versions/1.2.4"}, "FromImage", True),
        ({"id": version.replace("sigimgbuilderdev", "other")}, "FromImage", True),
        ({"id": IMAGE}, "FromImage", True),
        ({"id": f"{IMAGE}/versions/latest"}, "FromImage", True),
        ({"publisher": "Canonical", "offer": "ubuntu", "version": "latest"}, "FromImage", True),
        ({}, "Attach", True),
        ({"id": version}, "Attach", True),
        ({}, "Empty", True),
        ({"id": version}, None, True),
    ]
    for ref, create, expected in cases:
        profile = {"imageReference": ref, "osDisk": {"createOption": create} if create else {}}
        vm = {"type": "Microsoft.Compute/virtualMachines", "properties": {"storageProfile": profile}}
        assert matches(rule["if"], vm, values) == expected, (ref, create)
    assert not matches(rule["if"], {"type": "Microsoft.Storage/storageAccounts"}, values)


def validate(cli):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        shutil.copytree(STARTER / "bicep", root / "bicep", ignore=shutil.ignore_patterns("tests"))
        (root / "terraform").mkdir()
        shutil.copy(STARTER / "terraform/gallery-policy.json", root / "terraform")
        params = root / "bicep/run.bicepparam"
        for effect in (None, "Audit", "Deny"):
            text = "using './main.bicep'\n"
            if effect:
                text += "param approvedImageVersions = [{major: 1, minor: 2, patch: 3}]\n"
            if effect == "Deny":
                text += "param vmImagePolicyEffect = 'Deny'\n"
            params.write_text(text, encoding="utf-8")
            subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--subscription-id", SUB,
                            "--resource-group", "rg-image"], check=True)
            plan = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not plan["diagnostics"], plan["diagnostics"]
            resources = plan["predictedResources"]
            defs = [r for r in resources if r["type"].endswith("/policyDefinitions")]
            assignments = [r for r in resources if r["type"].endswith("/policyAssignments")]
            if not effect:
                assert not defs and not assignments
                continue
            definition, = defs
            assignment, = assignments
            assert assignment["id"].startswith(RG_ID + "/providers/Microsoft.Authorization/policyAssignments/")
            props = assignment["properties"]
            assert props["policyDefinitionId"] == definition["id"]
            assert props["parameters"]["effect"]["value"] == effect
            values = props["parameters"]["allowedImageIds"]["value"]
            assert values == [f"{IMAGE}/versions/1.2.3"], values
            rule = definition["properties"]["policyRule"]
            tf = json.loads((root / "terraform/gallery-policy.json").read_text(encoding="utf-8"))
            assert rule == tf["policyRule"] and definition["properties"]["parameters"] == tf["parameters"]
            check_fixtures(rule, values)
    print("Passed default, audit and deny snapshots, including 12 VM and non-VM policy fixtures.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    validate(parser.parse_args().bicep)
