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


def check_fixtures(rule, values, image):
    version = f"{image}/versions/1.2.3"
    assert rule["then"] == {"effect": "[parameters('effect')]"}
    cases = [
        ({"id": version}, "FromImage", False),
        ({"id": version.upper()}, "FromImage", False),
        ({"id": f"{image}/versions/1.2.4"}, "FromImage", True),
        ({"id": version.replace("sigimgbuilderdev", "other")}, "FromImage", True),
        ({"id": image}, "FromImage", True),
        ({"id": f"{image}/versions/latest"}, "FromImage", True),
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
        shutil.copytree(STARTER / "AVM_Bicep", root / "AVM_Bicep")
        for variant in ("bicep", "AVM_Bicep"):
            params = root / variant / "run.bicepparam"
            template = json.loads(subprocess.check_output([cli, "build", str(params.parent / "main.bicep"), "--stdout"]))
            build_entry = "imageTemplateAvm" if variant == "AVM_Bicep" else "imageTemplate"
            assert "builderPublish" in template["resources"][build_entry]["dependsOn"]
            for effect, generation in [(None, "V1"), ("Audit", "V1"), ("Deny", "V2")]:
                text = "using './main.bicep'\n"
                if generation == "V2":
                    text += "param imageGeneration = 'V2'\n"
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
                active_image = IMAGE if generation == "V1" else IMAGE + "-gen2"
                definitions = {r["id"]: r for r in resources if r["type"] == "Microsoft.Compute/galleries/images"}
                assert definitions[IMAGE]["properties"]["hyperVGeneration"] == "V1"
                assert set(definitions) == {IMAGE, active_image}
                assert definitions[active_image]["properties"]["hyperVGeneration"] == generation
                builder, = [r for r in resources if r["type"] == "Microsoft.VirtualMachineImages/imageTemplates"]
                source = builder["properties"]["source"]
                assert (source["publisher"], source["offer"], source["sku"]) == (
                    "Canonical", "ubuntu-22_04-lts", "server-gen1" if generation == "V1" else "server")
                assert builder["properties"]["distribute"][0]["galleryImageId"] == active_image
                publisher, = [r for r in resources if r["type"].endswith("/roleDefinitions")]
                grant, = [r for r in resources if r["type"].endswith("/roleAssignments")]
                assert publisher["properties"]["assignableScopes"] == [RG_ID]
                assert set(publisher["properties"]["permissions"][0]["actions"]) == {
                    "Microsoft.Compute/images/read", "Microsoft.Compute/images/write", "Microsoft.Compute/images/delete",
                    "Microsoft.Compute/galleries/read", "Microsoft.Compute/galleries/images/read",
                    "Microsoft.Compute/galleries/images/versions/read", "Microsoft.Compute/galleries/images/versions/write"}
                assert grant["id"].startswith(RG_ID + "/providers/Microsoft.Authorization/roleAssignments/")
                assert grant["properties"]["roleDefinitionId"] == publisher["id"]
                assert "/userAssignedIdentities/id-imgbuilder-dev" in grant["properties"]["principalId"]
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
                assert values == [f"{active_image}/versions/1.2.3"], values
                rule = definition["properties"]["policyRule"]
                tf = json.loads((root / "terraform/gallery-policy.json").read_text(encoding="utf-8"))
                assert rule == tf["policyRule"] and definition["properties"]["parameters"] == tf["parameters"]
                check_fixtures(rule, values, active_image)
    print("Passed six native and AVM snapshots for publication, permissions and VM policy behavior.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    validate(parser.parse_args().bicep)
