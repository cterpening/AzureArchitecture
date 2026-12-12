"""Compile tracked Bicep files, check ARM contracts and samples, and run starter suites.

The CLI must be on PATH or passed with --bicep. Restore published modules
before the audit using the commands in catalog/repository-audit.md. File
compilation uses --no-restore. Starter suites may restore modules to the CLI cache.
Historical split files are compiled and reported separately from active failures.
"""
import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
import json
from pathlib import Path
import re
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
EXCHANGE_PILOT = Path("security/pim-conditional-access/exchange-pilot")
DIAGNOSTIC = re.compile(r"^(.*?)\((\d+),(\d+)\) : (Warning|Error) ([^:]+): (.*)$")
CREDENTIAL_KEYS = {
    "adminpassword", "administratorloginpassword", "sqladministratorloginpassword",
    "clientsecret", "password", "sharedkey",
}
JSON_TYPES = {
    "array": list, "bool": bool, "int": int, "object": dict, "secureobject": dict,
    "string": str, "securestring": str,
}
# These starters let AKS choose the regional default and retain an explicit override.
REGIONAL_AKS_STARTERS = {
    "ai-ml/aks-azure-ai-foundry", "compute/aks-baseline", "compute/aks-microservices-service-mesh",
    "compute/aks-secure-baseline-pci", "compute/aks-workload-identity", "industry/gaming-backend",
}
# Workload resources that define these representative starters, independent of
# Bicep symbolic names. Dedicated starter suites also check conditions and wiring.
WORKLOAD_TYPES = {
    "ai-ml/ai-document-intelligence": {"Microsoft.CognitiveServices/accounts", "Microsoft.Storage/storageAccounts"},
    "compute/aks-workload-identity": {"Microsoft.ContainerService/managedClusters", "Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials"},
    "data/cosmos-db-serverless": {"Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers"},
    "database/mysql-flexible-server": {"Microsoft.DBforMySQL/flexibleServers/databases"},
    "devops/monitor-alerts-action-groups": {"Microsoft.Insights/actionGroups", "Microsoft.Insights/metricAlerts"},
    "disaster-recovery/backup-vault": {"Microsoft.DataProtection/backupVaults"},
    "disaster-recovery/aks-cross-region": {"Microsoft.ContainerRegistry/registries/replications", "Microsoft.ContainerService/managedClusters"},
    "devops/backup-recovery-vault": {"Microsoft.RecoveryServices/vaults/backupstorageconfig"},
    "governance/sovereign-landing-zone": {"Microsoft.Authorization/policyAssignments", "Microsoft.Resources/resourceGroups"},
    "hpc/cyclecloud-hpc": {"Microsoft.Compute/virtualMachines", "Microsoft.Storage/storageAccounts"},
    "hybrid/arc-enabled-kubernetes": {"Microsoft.Kubernetes/connectedClusters", "Microsoft.KubernetesConfiguration/extensions"},
    "industry/azure-digital-twins": {"Microsoft.DigitalTwins/digitalTwinsInstances", "Microsoft.Devices/IotHubs"},
    "integration/service-bus-premium": {"Microsoft.ServiceBus/namespaces/queues", "Microsoft.ServiceBus/namespaces/topics/subscriptions"},
    "networking/hub-spoke-topology": {"Microsoft.Network/virtualNetworks", "Microsoft.Network/virtualNetworks/virtualNetworkPeerings", "Microsoft.Network/azureFirewalls"},
    "networking/private-dns-zones": {"Microsoft.Network/privateDnsZones/virtualNetworkLinks"},
    "reliability/deployment-stamps": {"Microsoft.Network/trafficmanagerprofiles", "Microsoft.Web/sites"},
    "security/managed-identity-federation": {"Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials"},
    "storage/managed-disks-zrs": {"Microsoft.Compute/disks"},
    "storage/storage-lifecycle-mgmt": {"Microsoft.Storage/storageAccounts/managementPolicies"},
    "web/app-service-autoscale": {"Microsoft.Web/sites", "Microsoft.Insights/autoscalesettings"},
    "web/static-web-apps-cdn": {"Microsoft.Storage/storageAccounts/blobServices", "Microsoft.Cdn/profiles/endpoints"},
}


def run(*args):
    return subprocess.run(args, cwd=ROOT, capture_output=True, encoding="utf-8", errors="replace")


def tracked(*patterns):
    result = run("git", "ls-files", "-z", "--", *patterns)
    result.check_returncode()
    return [Path(name) for name in result.stdout.split("\0") if name]


def read_json(path):
    return json.loads((ROOT / path).read_text(encoding="utf-8-sig"))


def kind(path):
    if re.search(r"_part\d+\.bicep$", path.name):
        return "legacy-fragment"
    if path.parts[0] == "_template":
        return "scaffold"
    if path.suffix == ".bicepparam":
        return "parameter-file"
    if path.as_posix() == "governance/azure-blueprints/bicep/main.bicep":
        return "guidance-only"
    if path == EXCHANGE_PILOT / "main.bicep":
        return "graph-policy-payload"
    if path.name == "main.bicep":
        return "example" if "examples" in path.parts else "starter"
    return "module"


def parameter_schema(template, declaration):
    schema = dict(declaration)
    seen = set()
    while "$ref" in schema:
        reference = schema.pop("$ref")
        if reference in seen or not reference.startswith("#/definitions/"):
            raise ValueError(f"invalid local type reference {reference}")
        seen.add(reference)
        key = reference.removeprefix("#/definitions/").replace("~1", "/").replace("~0", "~")
        definition = template.get("definitions", {}).get(key)
        if not isinstance(definition, dict):
            raise ValueError(f"missing type definition {reference}")
        schema = {**definition, **schema}
    return schema


def validate_sample(template, sample):
    supplied = sample["parameters"]
    declared = template.get("parameters", {})
    errors = [f"undeclared parameter: {name}" for name in sorted(supplied.keys() - declared.keys())]
    for name, declaration in declared.items():
        try:
            spec = parameter_schema(template, declaration)
        except ValueError as error:
            errors.append(f"invalid parameter schema for {name}: {error}")
            continue
        if name not in supplied:
            if "defaultValue" not in spec and not spec.get("nullable"):
                errors.append(f"missing required parameter: {name}")
            continue
        parameter = supplied[name]
        if "reference" in parameter:
            reference = parameter["reference"]
            vault = reference.get("keyVault") if isinstance(reference, dict) else None
            if (spec.get("type", "").lower() != "securestring" or "value" in parameter
                    or not isinstance(vault, dict) or not re.fullmatch(
                        r"/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\.KeyVault/vaults/[^/]+",
                        str(vault.get("id", "")), re.I) or not reference.get("secretName")):
                errors.append(f"invalid Key Vault reference: {name}")
            continue
        if "value" not in parameter:
            errors.append(f"missing parameter value: {name}")
            continue
        value = parameter["value"]
        if value is None and spec.get("nullable"):
            continue
        if spec["type"].lower() in {"securestring", "secureobject"} and value:
            errors.append(f"secure parameter has a literal sample value: {name}")
            continue
        expected = JSON_TYPES.get(spec.get("type", "").lower())
        if expected and type(value) is not expected:
            errors.append(f"wrong parameter type: {name}")
            continue
        if "allowedValues" in spec and value not in spec["allowedValues"]:
            errors.append(f"parameter outside allowedValues: {name}")
        if isinstance(value, (str, list)):
            if not spec.get("minLength", 0) <= len(value) <= spec.get("maxLength", len(value)):
                errors.append(f"parameter outside length bounds: {name}")
        if type(value) is int and not spec.get("minValue", value) <= value <= spec.get("maxValue", value):
            errors.append(f"parameter outside numeric bounds: {name}")
    return errors


def credential_issues(obj, parameters):
    if isinstance(obj, dict):
        for name, value in obj.items():
            if name.lower() in CREDENTIAL_KEYS and isinstance(value, str) and value:
                if not value.startswith("[") or value.startswith("[["):
                    yield f"has a literal credential in {name}"
                parameter = re.fullmatch(r"\[parameters\('([^']+)'\)\]", value, re.IGNORECASE)
                if parameter and parameter[1] in parameters and parameters[parameter[1]]["type"].lower() != "securestring":
                    yield f"uses a non-secure parameter for {name}"
            yield from credential_issues(value, parameters)
    elif isinstance(obj, list):
        for value in obj:
            yield from credential_issues(value, parameters)


def deployed_resources(template):
    resources = template.get("resources", [])
    declarations = resources.values() if isinstance(resources, dict) else resources
    return [resource for resource in declarations if not resource.get("existing")]


def workload_types(template):
    for resource in deployed_resources(template):
        resource_type = resource["type"].lower()
        yield resource_type
        if resource_type == "microsoft.resources/deployments":
            properties = resource.get("properties")
            nested = properties.get("template") if isinstance(properties, dict) else None
            if isinstance(nested, dict):
                yield from workload_types(nested)


def check_template(template, classification, path):
    errors = []
    parameters = {name: parameter_schema(template, spec) for name, spec in template.get("parameters", {}).items()}
    resources = template["resources"]
    if classification in {"starter", "example"} and not resources:
        errors.append("starter contains no resource declarations")
    declarations = deployed_resources(template)
    if classification == "graph-policy-payload":
        policies = template.get("outputs", {}).get("policies", {})
        if declarations or policies.get("type", "").lower() != "array" or not ("value" in policies or "copy" in policies):
            errors.append("Exchange pilot must render the policies array for its Graph writer without deploying ARM resources.")
    region_default_entry = (path.name == "main.bicep" and path.parent.name == "bicep"
                            and path.parents[1].as_posix() in REGIONAL_AKS_STARTERS)
    if region_default_entry or path.as_posix() == "industry/gaming-backend/bicep/modules/game-servers.bicep":
        if template.get("parameters", {}).get("kubernetesVersion", {}).get("defaultValue") != "":
            errors.append("kubernetesVersion must default to the region's AKS version")
        for resource in declarations:
            if resource["type"].lower() == "microsoft.containerservice/managedclusters":
                override = "if(empty(parameters('kubernetesVersion')), createObject(), createObject('kubernetesVersion', parameters('kubernetesVersion')))"
                if override not in str(resource.get("properties", {})):
                    errors.append("AKS must omit kubernetesVersion by default and send an explicit override")
        if path.as_posix() == "industry/gaming-backend/bicep/main.bicep":
            if not any(r.get("properties", {}).get("parameters", {}).get("kubernetesVersion", {}).get("value")
                       == "[parameters('kubernetesVersion')]" for r in declarations if r["type"].lower() == "microsoft.resources/deployments"):
                errors.append("the gaming backend must forward kubernetesVersion to its game server module")
    if classification == "starter":
        expected = WORKLOAD_TYPES.get(path.parents[1].as_posix(), set())
        actual = set(workload_types(template))
        errors.extend(f"missing workload resource: {name}" for name in sorted(expected) if name.lower() not in actual)
    for name, spec in parameters.items():
        value = spec.get("defaultValue")
        if (spec.get("type", "").lower() in {"securestring", "secureobject"} and value
                and (not isinstance(value, str) or not value.startswith("[") or value.startswith("[["))):
            errors.append(f"secure parameter has a literal default: {name}")
    for resource in declarations:
        resource_type = resource["type"].lower()
        props = resource.get("properties", {})
        if not isinstance(props, dict):
            continue
        for issue in sorted(set(credential_issues(props, parameters))):
            errors.append(f"{resource_type} {issue}")
        if (resource_type == "microsoft.insights/diagnosticsettings" and props.get("logs")
                and re.search(r"resourceId\('Microsoft\.Storage/storageAccounts'\s*,", str(resource.get("scope", "")), re.I)):
            errors.append("storage data-plane logs must target a storage service instead of the storage account")
        if resource_type == "microsoft.documentdb/databaseaccounts" and props.get("databaseAccountOfferType") != "Standard":
            errors.append("Cosmos DB account must select its Standard offer")
        if resource_type == "microsoft.insights/metricalerts":
            for criterion in props["criteria"].get("allOf", []):
                if criterion.get("criterionType") == "StaticThresholdCriterion" and "timeAggregation" not in criterion:
                    errors.append("static metric criterion is missing timeAggregation")
        if resource_type == "microsoft.orbital/spacecrafts" and not {"tleLine1", "tleLine2"} <= props.keys():
            errors.append("spacecraft requires both TLE lines")
        if resource_type == "microsoft.elasticsan/elasticsans" and "extendedCapacitySizeTiB" not in props:
            errors.append("Elastic SAN requires extendedCapacitySizeTiB")
    for name, output in template.get("outputs", {}).items():
        expression = str(output.get("value", "")).lower()
        if any(call in expression for call in ("listkeys(", "listconnectionstrings(")):
            if output.get("type", "").lower() not in {"securestring", "secureobject"}:
                errors.append(f"key or connection-string output must be secure: {name}")
    return errors


def diagnostics(stderr):
    warnings, errors = Counter(), {}
    for line in stderr.splitlines():
        match = DIAGNOSTIC.match(line)
        if not match:
            continue
        source, row, _, severity, code, message = match.groups()
        if severity == "Warning":
            warnings[code] += 1
            continue
        if code not in errors:
            path = Path(source)
            relative = path.relative_to(ROOT).as_posix() if path.is_relative_to(ROOT) else path.name
            example = message.split(" [https:")[0].replace(str(ROOT) + "\\", "").replace(ROOT.as_posix() + "/", "")
            errors[code] = {"count": 0, "firstLocation": f"{relative}:{row}", "example": example}
        errors[code]["count"] += 1
    return dict(sorted(warnings.items())), errors


def audit_file(binary, path, samples):
    category = kind(path)
    command = "build-params" if category == "parameter-file" else "build"
    result = run(binary, command, str(path), "--no-restore", "--stdout")
    warnings, errors = diagnostics(result.stderr)
    record = {"path": path.as_posix(), "kind": category,
              "compile": "failed" if result.returncode else "passed", "warnings": warnings}
    if result.returncode:
        record["errors"] = errors or {"cli": result.stderr.strip() or f"exit {result.returncode}"}
        return record
    if category == "legacy-fragment":
        return record
    compiled = json.loads(result.stdout)
    if category == "parameter-file":
        issues = validate_sample(json.loads(compiled["templateJson"]), json.loads(compiled["parametersJson"]))
    else:
        issues = check_template(compiled, category, path)
        if path.name == "main.bicep":
            for sample in samples.get(path.parent, []):
                try:
                    sample_issues = validate_sample(compiled, read_json(sample))
                except (ValueError, TypeError, KeyError, AttributeError) as error:
                    sample_issues = [f"invalid parameters document ({type(error).__name__})"]
                issues.extend(f"{sample.name}: {message}" for message in sample_issues)
                record.setdefault("samples", {})[sample.name] = "failed" if sample_issues else "passed"
    record["structuralChecks"] = "failed" if issues else "passed"
    if issues:
        record["issues"] = issues
    return record


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--jobs", type=int, default=4)
    parser.add_argument("--report", type=Path, default=ROOT / "catalog/bicep-audit.json")
    args = parser.parse_args()
    if args.jobs < 1:
        parser.error("--jobs must be positive")
    version = run(args.bicep, "--version")
    version.check_returncode()
    inputs = tracked("*.bicep", "*.bicepparam")
    sample_files = tracked("*/bicep/*parameters*.json", "*/AVM_Bicep/*parameters*.json")
    by_directory = {}
    legacy_samples = []
    for path in sample_files:
        if path.name == "parameters_caf_compliant.json" or not (ROOT / path.parent / "main.bicep").exists():
            legacy_samples.append(path.as_posix())
        else:
            by_directory.setdefault(path.parent, []).append(path)
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        files = []
        for index, record in enumerate(pool.map(lambda path: audit_file(args.bicep, path, by_directory), inputs), 1):
            files.append(record)
            if index % 50 == 0 or index == len(inputs):
                print(f"Checked {index}/{len(inputs)} Bicep files", flush=True)
    # Starter suites only compile or simulate in their own temporary directories.
    def check_suite(entry):
        if entry.suffix == ".bicep":
            runner = Path("scripts/avm-bicep-batches/check.py")
            command = [str(runner), str(entry.parent)]
        else:
            runner = entry
            command = [str(runner)]
        result = run(sys.executable, *command, "--bicep", args.bicep)
        item = {"path": entry.as_posix(), "status": "failed" if result.returncode else "passed"}
        if runner != entry:
            item["runner"] = runner.as_posix()
        if result.returncode:
            item["error"] = (result.stderr or result.stdout).strip().splitlines()[-1]
        return item

    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        suites = []
        dedicated = tracked("*/bicep/tests/validate.py", "*/AVM_Bicep/tests/validate.py",
                            (EXCHANGE_PILOT / "tests/test_policy.py").as_posix())
        dedicated_roots = {suite.parents[1] for suite in dedicated}
        shared = [path for path in inputs if path.parent.name == "AVM_Bicep" and path.name == "main.bicep"
                  and path.parent not in dedicated_roots]
        for result in pool.map(check_suite, sorted([*dedicated, *shared])):
            suites.append(result)
            print(f"{result['status']}: {result['path']}", flush=True)
    active = [f for f in files if f["kind"] != "legacy-fragment"]
    warnings = Counter()
    for item in files:
        warnings.update(item["warnings"])
    summary = {
        "files": len(files), "active": len(active),
        "activeCompileFailures": sum(f["compile"] == "failed" for f in active),
        "activeStructuralFailures": sum(f.get("structuralChecks") == "failed" for f in active),
        "legacyFragments": len(files) - len(active),
        "legacyCompileFailures": sum(f["compile"] == "failed" for f in files if f["kind"] == "legacy-fragment"),
        "checkedJsonSamples": sum(len(f.get("samples", {})) for f in active),
        "legacyJsonSamples": len(legacy_samples),
        "suitesPassed": sum(s["status"] == "passed" for s in suites), "suites": len(suites),
        "compilerWarningsAcrossInvocations": sum(warnings.values()), "warningsByCode": dict(sorted(warnings.items())),
    }
    head = run("git", "rev-parse", "HEAD")
    head.check_returncode()
    report = {"bicep": version.stdout.strip(), "checkoutCommit": head.stdout.strip(),
              "checkedUtc": datetime.now(timezone.utc).isoformat(timespec="seconds"),
              "mode": "Local compilation (--no-restore), ARM structural and parameter checks, and starter suites. No Azure deployment.",
              "summary": summary, "legacyJsonSamples": legacy_samples, "suites": suites, "files": files}
    args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps(summary, indent=2))
    return int(bool(summary["activeCompileFailures"] or summary["activeStructuralFailures"]
                    or summary["suitesPassed"] != summary["suites"]))


if __name__ == "__main__":
    sys.exit(main())
