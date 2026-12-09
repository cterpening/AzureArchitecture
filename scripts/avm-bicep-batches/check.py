"""Compile an AVM starter and compare its offline ARM deployment snapshots with the original."""

import argparse
import copy
import json
from pathlib import Path
import re
import subprocess
import tempfile


FIXTURES = {
    "owner": "test-team", "costCenter": "CC-100", "environment": "dev", "projectName": "avmtest",
    "prefix": "avmtest", "location": "eastus2", "apiAudience": "api://00000000-0000-0000-0000-000000000002",
    "deployingPrincipalId": "00000000-0000-0000-0000-000000000003", "clusterCertThumbprint": "1" * 40,
    "resourceSuffix": "avmtest",
}


def run(cli, *args):
    result = subprocess.run([cli, *map(str, args)], capture_output=True, text=True, encoding="utf-8")
    if result.returncode:
        raise RuntimeError(result.stderr or result.stdout)


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def build(cli, main, path):
    run(cli, "restore", main)
    run(cli, "build", main, "--no-restore", "--outfile", path)
    return read(path)


def snapshot(cli, template, params, label):
    values = template.with_name(label + ".inputs.json")
    values.write_text(json.dumps(params), encoding="utf-8")
    source = template.with_name(label + ".bicepparam")
    statements = [f"using './{template.name}'", *(
        f"param {key} = loadJsonContent('./{values.name}').{key}" for key in params)]
    source.write_text("\n".join(statements) + "\n", encoding="utf-8")
    run(cli, "snapshot", source, "--mode", "overwrite", "--subscription-id", "00000000-0000-0000-0000-000000000001",
        "--resource-group", "rg-avm-test", "--location", "eastus2", "--deployment-name", "local-avm-test")
    result = read(source.with_suffix(".snapshot.json"))
    if result["diagnostics"]:
        raise ValueError(result["diagnostics"])
    return result


def normalize(value):
    # Azure assigns a new API version to the AVM resource. Preserve symbolic references
    # (resource ID, property and accessor) when comparing values only Azure can allocate.
    if isinstance(value, str) and value.startswith("["):
        return re.sub(r", '\d{4}-\d\d-\d\d(?:-preview)?'(?=,|\))", ", 'API'", value)
    if isinstance(value, dict):
        return {k: normalize(v) for k, v in value.items() if v is not None}
    if isinstance(value, list):
        return [normalize(v) for v in value]
    return value


def contract(resource):
    result = copy.deepcopy(resource)
    result.pop("apiVersion")
    props = result.setdefault("properties", {})
    identity = result.get("identity") or {}
    if isinstance(identity.get("type"), str):
        identity["type"] = sorted(part.strip() for part in identity["type"].split(","))
    # Compare effective service defaults too. An omitted setting in the original
    # must match Azure's default when an AVM sends an explicit value.
    kind = result["type"].lower()
    if kind == "microsoft.cognitiveservices/accounts":
        for key in ("disableLocalAuth", "restrictOutboundNetworkAccess", "dynamicThrottlingEnabled", "restore"):
            props.setdefault(key, False)
        props.setdefault("publicNetworkAccess", "Enabled")
        if props.get("networkAcls"):
            for key in ("ipRules", "virtualNetworkRules"):
                props["networkAcls"].setdefault(key, [])
    elif kind == "microsoft.search/searchservices":
        for key, default in {"disableLocalAuth": False, "replicaCount": 1, "partitionCount": 1,
                             "publicNetworkAccess": "enabled", "hostingMode": "default", "computeType": "Default",
                             "encryptionWithCmk": {"enforcement": "Unspecified"}}.items():
            props.setdefault(key, default)
        for key in ("publicNetworkAccess", "hostingMode"):
            props[key] = props[key].lower()
    elif kind == "microsoft.recoveryservices/vaults":
        # Both names designate the Standard Recovery Services vault SKU.
        if result["sku"]["name"] in {"RS0", "Standard"}:
            result["sku"]["name"] = "RS0"
            result["sku"].setdefault("tier", "Standard")
        props.setdefault("securitySettings", {})
        props.setdefault("publicNetworkAccess", "Enabled")
        soft_delete = props["securitySettings"].get("softDeleteSettings")
        if soft_delete is not None:
            soft_delete.setdefault("enhancedSecurityState", "Enabled")
            soft_delete.setdefault("softDeleteRetentionPeriodInDays", 14)
    elif kind == "microsoft.machinelearningservices/workspaces":
        result.setdefault("kind", "Default")
        result.setdefault("sku", {"name": "Basic", "tier": "Basic"})
        props.setdefault("friendlyName", result["name"])
        props.setdefault("hbiWorkspace", False)
        props.setdefault("publicNetworkAccess", "Enabled")
    elif kind == "microsoft.digitaltwins/digitaltwinsinstances":
        props.setdefault("publicNetworkAccess", "Enabled")
    elif kind == "microsoft.maps/accounts" and result["sku"]["name"] == "G2":
        result.setdefault("kind", "Gen2")
        props.setdefault("cors", {"corsRules": []})
        props.setdefault("locations", [])
        props.setdefault("linkedResources", [])
    elif kind == "microsoft.web/staticsites":
        props.setdefault("enterpriseGradeCdnStatus", "Disabled")
        props.setdefault("stagingEnvironmentPolicy", "Enabled")
        props.setdefault("allowConfigFileUpdates", True)
        if not props.get("repositoryUrl"):
            props.setdefault("provider", "None")
    elif kind == "microsoft.eventgrid/topics":
        result.setdefault("kind", "Azure")
        props.setdefault("disableLocalAuth", False)
    return normalize(result)


def expected_resource(resource, reviewed):
    value = contract(resource)
    settings = reviewed.get(resource["type"].casefold(), {}).get("settings", {})
    for path, explicit_value in settings.items():
        node = value
        *parents, key = path.split(".")
        for parent in parents:
            node = node.setdefault(parent, {})
        # An explicitly configured value in the original always takes priority.
        node.setdefault(key, explicit_value)
    return value


def cases(template, base):
    required = {}
    samples = sorted(base.glob("*parameters*.json"))
    sample = read(samples[0]).get("parameters", {}) if samples else {}
    for name, spec in template.get("parameters", {}).items():
        if "defaultValue" in spec or spec.get("nullable"):
            continue
        if spec.get("type", "").lower() == "securestring":
            # This is input to the local snapshot evaluator only.
            required[name] = "Offline-Snapshot-Fixture-42!"
        elif name in sample and "value" in sample[name]:
            required[name] = sample[name]["value"]
        elif name in FIXTURES:
            required[name] = FIXTURES[name]
        else:
            raise ValueError(f"Supply a local fixture for required input {name} in {base}")
    custom = dict(required)
    for name, value in {"environment": "prod", "owner": "operations-test", "costCenter": "CC-999",
                        "location": "westus2", "replicaCount": 2, "enableMonitoring": False,
                        "enableSemanticSearch": False, "enableMetadataSearch": True}.items():
        if name in template["parameters"]:
            spec = template["parameters"][name]
            if name == "environment":
                value = "dev" if spec.get("defaultValue") == "prod" else "prod"
                if spec.get("allowedValues") and value not in spec["allowedValues"]:
                    value = next((v for v in spec["allowedValues"] if v != spec.get("defaultValue")), spec["allowedValues"][0])
            custom[name] = value
    if custom == required:
        raise ValueError(f"A workload-specific variation is required for {base}")
    return [("defaults", required), ("custom", custom)]


def check(path, cli):
    path = path.resolve()
    original = path.parent / "bicep"
    with tempfile.TemporaryDirectory(prefix="avm-snapshot-") as tmp:
        base_arm, variant_arm = Path(tmp) / "original.json", Path(tmp) / "variant.json"
        base = build(cli, original / "main.bicep", base_arm)
        variant = build(cli, path / "main.bicep", variant_arm)
        parameters = variant["parameters"].copy()
        telemetry = parameters.pop("enableAvmTelemetry", None)
        if not telemetry or telemetry.get("defaultValue") is not False or parameters != base["parameters"]:
            raise ValueError("Inputs or AVM telemetry defaults differ")
        source = (path / "main.bicep").read_text(encoding="utf-8-sig")
        calls = re.findall(r"^module \w+ '(br/public:avm/[^']+:\d+\.\d+\.\d+)'", source, re.M)
        if not calls:
            raise ValueError("No pinned public AVM module call found")
        declarations = variant["resources"]
        resources = declarations.values() if isinstance(declarations, dict) else declarations
        modules = [r for r in resources if r["type"].lower() == "microsoft.resources/deployments" and
                   "enableTelemetry" in r["properties"].get("template", {}).get("parameters", {})]
        if len(modules) < len(calls) or any(r["properties"]["parameters"].get("enableTelemetry", {}).get("value")
                                           != "[parameters('enableAvmTelemetry')]" for r in modules):
            raise ValueError("AVM telemetry switch is disconnected")
        registry = read(Path(__file__).resolve().parents[2] / "catalog/avm-source-snapshot.json")["modules"]
        entries = {f"{m['source']}:{m['release']}": m for m in registry if m["language"] == "Bicep" and m.get("release")}
        kinds = {entries[call]["arm"].casefold() for call in calls if entries[call].get("arm")}
        profiles = read(Path(__file__).with_name("reviewed-settings.json"))
        reviewed = {k.casefold(): v for k, v in profiles.items() if k.casefold() in kinds}
        for options in reviewed.values():
            print(options["note"])
        for label, values in cases(base, original):
            reference = snapshot(cli, base_arm, values, label)
            settings = dict(values, enableAvmTelemetry=True) if label == "custom" else values
            candidate = snapshot(cli, variant_arm, settings, label)
            left = {r["id"]: expected_resource(r, reviewed) for r in reference["predictedResources"]}
            right = {r["id"]: contract(r) for r in candidate["predictedResources"]}
            if left.keys() != right.keys():
                raise ValueError(f"{label}: resource identity differences {left.keys() ^ right.keys()}")
            for rid in left:
                if left[rid] != right[rid]:
                    raise ValueError(f"{label}: {rid} properties differ\noriginal={left[rid]}\nAVM={right[rid]}")
            if normalize(reference["outputs"]) != normalize(candidate["outputs"]):
                raise ValueError(f"{label}: output differences\noriginal={reference['outputs']}\nAVM={candidate['outputs']}")
            print(f"{path.parent.name} {label}: {len(left)} resources and {len(reference['outputs'])} outputs matched")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("variant", type=Path)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    check(args.variant, args.bicep)
