"""Compile an AVM starter and compare its offline ARM deployment snapshots with the original."""

import argparse
import json
from pathlib import Path
import re
import subprocess
import tempfile

from compute_settings import (
    expand_compute_children, expected_compute_network, make_compute_snapshot_readable, normalize_compute,
)
from governance_storage_settings import (
    example_governance_storage, governance_storage_resources, normalize_governance_storage, vary_governance_storage,
)
from redis_snapshot import resolve_cluster_sku


FIXTURES = {
    "sapSid": "DEV",
    "onpremGatewayIp": "203.0.113.8", "vaultName": "kv-avm-local-test",
    "privateEndpointSubnetId": "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.Network/virtualNetworks/wp-vnet/subnets/endpoints",
    "aksOidcIssuerUrl": "https://issuer.example.test/",
    "sqlAdminGroupName": "sql-test-admin", "sqlAdminGroupId": "00000000-0000-0000-0000-000000000008",
    "owner": "test-team", "costCenter": "CC-100", "environment": "dev", "projectName": "avmtest",
    "prefix": "avmtest", "location": "eastus2", "apiAudience": "api://00000000-0000-0000-0000-000000000002",
    "deployingPrincipalId": "00000000-0000-0000-0000-000000000003", "clusterCertThumbprint": "1" * 40,
    "resourceSuffix": "avmtest", "namePrefix": "avmtest", "bootstrapVaultName": "kv-avm-bootstrap",
    "adminEmail": "site-owner@example.invalid", "pgAdminObjectId": "00000000-0000-0000-0000-000000000004",
    "pgAdminGroupName": "test-postgres-admins", "sqlAdminGroupName": "test-sql-admins",
    "sqlAdminObjectId": "00000000-0000-0000-0000-000000000005",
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


def pinned_modules(entry, required=True):
    found = []
    pending, seen = [entry], set()
    while pending:
        source_file = pending.pop().resolve()
        if source_file in seen:
            continue
        seen.add(source_file)
        source = source_file.read_text(encoding="utf-8-sig")
        for ref in re.findall(r"^\s*module \w+ '([^']+)'", source, re.M):
            if ref.startswith("br/public:avm/"):
                if not re.fullmatch(r"br/public:avm/[^']+:\d+\.\d+\.\d+", ref):
                    raise ValueError(f"Unpinned AVM module {ref} in {source_file}")
                found.append(ref)
            elif ref.endswith(".bicep"):
                pending.append(source_file.parent / ref)
    if required and not found:
        raise ValueError("No pinned public AVM module call found")
    return found


def telemetry_wiring(template):
    count = 0
    resources = template["resources"]
    if not isinstance(resources, (list, dict)):
        return count
    for resource in resources.values() if isinstance(resources, dict) else resources:
        if resource["type"].casefold() != "microsoft.resources/deployments":
            continue
        deployment = resource.get("properties")
        nested = deployment.get("template") if isinstance(deployment, dict) else None
        if not isinstance(nested, dict):
            continue
        parameters = nested.get("parameters", {})
        if not isinstance(parameters, dict):
            continue
        switch = next((k for k in ("enableAvmTelemetry", "enableTelemetry") if k in parameters), None)
        if not switch:
            continue
        passed = deployment.get("parameters", {})
        binding = passed.get(switch) if isinstance(passed, dict) else None
        if not isinstance(binding, dict) or binding.get("value") != "[parameters('enableAvmTelemetry')]":
            raise ValueError(f"AVM telemetry switch is disconnected in {resource['name']}")
        count += telemetry_wiring(nested) if switch == "enableAvmTelemetry" else 1
    return count


def snapshot(cli, template, params, label, *, tenant_id=None):
    values = template.with_name(label + ".inputs.json")
    values.write_text(json.dumps(params), encoding="utf-8")
    source = template.with_name(label + ".bicepparam")
    statements = [f"using './{template.name}'", *(
        f"param {key} = loadJsonContent('./{values.name}').{key}" for key in params)]
    source.write_text("\n".join(statements) + "\n", encoding="utf-8")
    schema = read(template)["$schema"].rsplit("/", 1)[-1].lower()
    subscription = ("--subscription-id", "00000000-0000-0000-0000-000000000001")
    scopes = {"deploymenttemplate.json#": (*subscription, "--resource-group", "rg-avm-test"),
              "subscriptiondeploymenttemplate.json#": subscription, "tenantdeploymenttemplate.json#": (),
              "managementgroupdeploymenttemplate.json#": ("--management-group-id", "mg-avm-test")}
    tenant = ("--tenant-id", tenant_id) if tenant_id else ()
    run(cli, "snapshot", source, "--mode", "overwrite", *scopes[schema], *tenant,
        "--location", "eastus2", "--deployment-name", "local-avm-test")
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
    result = normalize(resource)
    result.pop("apiVersion")
    props = result.setdefault("properties", {})
    identity = result.get("identity") or {}
    if isinstance(identity.get("type"), str):
        identity["type"] = sorted(part.strip() for part in identity["type"].split(","))
    # Compare effective service defaults too. An omitted setting in the original
    # must match Azure's default when an AVM sends an explicit value.
    kind = result["type"].lower()
    if kind == "microsoft.sql/managedinstances":
        sku = result["sku"]
        if sku.get("capacity") is not None and sku["capacity"] == props.get("vCores"):
            del sku["capacity"]  # Both fields describe the same provisioned core count.
        if "_" in sku["name"]:
            sku.setdefault("family", sku["name"].split("_")[-1])
            sku.setdefault("tier", "BusinessCritical" if sku["name"].startswith("BC_") else "GeneralPurpose")
    if kind == "microsoft.cache/redis" and props["sku"]["name"] == "Premium":
        for field in ("replicasPerMaster", "replicasPerPrimary"):
            props.setdefault(field, 1)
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
    elif kind == "microsoft.eventhub/namespaces":
        props.setdefault("kafkaEnabled", result["sku"]["name"] != "Basic")
    elif kind == "microsoft.servicebus/namespaces":
        sku = result["sku"]
        sku.setdefault("tier", sku["name"])
        props.setdefault("premiumMessagingPartitions", 1 if sku["name"] == "Premium" else 0)
    elif kind == "microsoft.apimanagement/service" and result["sku"]["name"] != "Consumption":
        props.setdefault("developerPortalStatus", "Enabled")
        props.setdefault("customProperties", {})
    elif kind == "microsoft.network/firewallpolicies" and props.get("insights", {}).get("isEnabled"):
        props["insights"].setdefault("retentionDays", 365)
    elif kind == "microsoft.synapse/workspaces":
        storage = props["defaultDataLakeStorage"]
        endpoint = re.fullmatch(r"\[reference\('([^']+)', '[^']+'\)\.primaryEndpoints\.dfs\]", storage["accountUrl"])
        if endpoint:
            storage.setdefault("resourceId", endpoint[1])
        local_url = re.fullmatch(r"https://([a-z0-9]+)\.dfs\.core\.windows\.net/?", storage["accountUrl"])
        if local_url:
            group, _, _ = result["id"].partition("/providers/")
            storage.setdefault("resourceId", f"{group}/providers/Microsoft.Storage/storageAccounts/{local_url[1]}")
        if props.get("managedVirtualNetwork"):
            storage.setdefault("createManagedPrivateEndpoint", False)
            props.setdefault("managedVirtualNetworkSettings", {"allowedAadTenantIdsForLinking": [],
                             "linkedAccessCheckOnTargetResource": False, "preventDataExfiltration": False})
        props.setdefault("publicNetworkAccess", "Enabled")
        # The evaluator redacts secure inputs. Synapse AVM omits the value for an empty
        # password. Both test cases supply a nonempty local fixture for this parameter.
        password = props.get("sqlAdministratorLoginPassword", "")
        guarded = re.fullmatch(r"\[if\(not\(empty\((parameters\('[^']+'\))\)\), "
                               r"parameters\('sqlAdministratorLoginPassword'\), null\(\)\)\]", password)
        if guarded:
            props["sqlAdministratorLoginPassword"] = f"[{guarded[1]}]"
    elif kind == "microsoft.dbforpostgresql/flexibleservers":
        props.setdefault("createMode", "Default")
        props.setdefault("replicationRole", "None")
        network = props.setdefault("network", {})
        network.setdefault("publicNetworkAccess", "Disabled" if network.get("delegatedSubnetResourceId") else "Enabled")
        props.setdefault("authConfig", {"activeDirectoryAuth": "Disabled", "passwordAuth": "Enabled"})
        props.setdefault("maintenanceWindow", {"customWindow": "Disabled"})
        window = props["maintenanceWindow"]
        if window.get("customWindow") == "Disabled":
            for field in ("dayOfWeek", "startHour", "startMinute"):
                window.setdefault(field, 0)
        availability = props.get("highAvailability", {})
        if availability.get("mode") == "Disabled" and availability.get("standbyAvailabilityZone") == "":
            availability.pop("standbyAvailabilityZone")
    elif kind == "microsoft.dbformysql/flexibleservers":
        # Snapshot keeps the secure binding symbolic inside the AVM's nonempty-password guard.
        guarded = re.fullmatch(r"\[if\(not\(empty\((parameters\('[^']+'\))\)\), "
                               r"parameters\('administratorLoginPassword'\), null\(\)\)\]",
                               props.get("administratorLoginPassword", ""))
        if guarded:
            props["administratorLoginPassword"] = f"[{guarded[1]}]"
    elif kind == "microsoft.documentdb/databaseaccounts":
        capabilities = props.setdefault("capabilities", [])
        if {"name": "EnableServerless"} in capabilities:
            capabilities.remove({"name": "EnableServerless"})
            props.setdefault("capacityMode", "Serverless")
        props.setdefault("capacityMode", "Provisioned")
        for region in props.get("locations", []):
            region.setdefault("isZoneRedundant", False)
        if {"name": "EnableCassandra"} in capabilities:
            props.setdefault("enableCassandraConnector", False)
    elif kind == "microsoft.documentdb/databaseaccounts/sqldatabases":
        props.setdefault("options", {})
    elif kind == "microsoft.documentdb/databaseaccounts/cassandrakeyspaces":
        result.setdefault("tags", {})
    elif kind == "microsoft.purview/accounts":
        props.setdefault("managedResourceGroupName", f"managed-rg-{result['name']}")
    elif kind == "microsoft.network/networksecuritygroups":
        props.setdefault("flushConnection", False)
        for rule in props.get("securityRules", []):
            for field in ("sourcePortRanges", "destinationPortRanges", "sourceAddressPrefixes",
                          "destinationAddressPrefixes", "sourceApplicationSecurityGroups", "destinationApplicationSecurityGroups"):
                rule["properties"].setdefault(field, [])
    elif kind == "microsoft.network/natgateways":
        props.setdefault("publicIpAddressesV6", [])
        props.setdefault("publicIpPrefixesV6", [])
    elif kind == "microsoft.logic/workflows":
        props.setdefault("accessControl", {})
        props.setdefault("endpointsConfiguration", {})
        if "definition" in props:
            props["definition"].setdefault("outputs", {})
    elif kind == "microsoft.web/hostingenvironments" and "kind" in result:
        result["kind"] = result["kind"].casefold()
        subnet = props.get("virtualNetwork", {})
        resource_id = subnet.get("id", "")
        if resource_id.startswith("[") and resource_id.endswith("]"):
            subnet.setdefault("subnet", f"[last(split({resource_id[1:-1]}, '/'))]")
        elif resource_id:
            subnet.setdefault("subnet", resource_id.rsplit("/", 1)[-1])
    elif kind == "microsoft.signalrservice/webpubsub" and result["sku"]["name"] in {"Standard_S1", "Free_F1"}:
        result["sku"].setdefault("tier", "Standard" if result["sku"]["name"] == "Standard_S1" else "Free")
    elif kind == "microsoft.sql/servers" and props.get("administrators"):
        props["administrators"].setdefault("administratorType", "ActiveDirectory")
    elif kind == "microsoft.cache/redisenterprise/databases":
        props.setdefault("modules", [])
        props.setdefault("deferUpgrade", "NotDeferred")
    elif kind == "microsoft.appconfiguration/configurationstores":
        result["sku"]["name"] = result["sku"]["name"].casefold()
    elif kind == "microsoft.keyvault/vaults" and isinstance(props.get("publicNetworkAccess"), str):
        props["publicNetworkAccess"] = props["publicNetworkAccess"].casefold()
    elif kind == "microsoft.virtualmachineimages/imagetemplates":
        for dist in props.get("distribute", []):
            if dist["type"] == "SharedImage":
                dist.setdefault("artifactTags", {})
                dist.setdefault("excludeFromLatest", False)
                dist.setdefault("storageAccountType", "Standard_LRS")
    normalize_compute(result)
    normalize_governance_storage(result)
    return normalize(result)


def expected_resource(resource, reviewed):
    value = contract(resource)
    kind = resource["type"].casefold()
    settings = reviewed.get(kind, {}).get("settings", {})
    if kind == "microsoft.cdn/profiles" and kind in reviewed and value["sku"]["name"] == "Standard_Microsoft":
        value["properties"].setdefault("originResponseTimeoutSeconds",
            f"[coalesce(reference('{value['id']}', 'API').originResponseTimeoutSeconds, 60)]")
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
    sample = {**example_governance_storage(base), **sample}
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
    if template["parameters"].get("originKind", {}).get("defaultValue") == "existing" and "existingOriginHostName" in template["parameters"]:
        required["existingOriginHostName"] = "origin.example.test"
    custom = dict(required)
    if "existingOriginHostName" in required and "blob-website" in template["parameters"]["originKind"].get("allowedValues", []):
        custom.update(originKind="blob-website", existingOriginHostName="")
    for name, value in {"environment": "prod", "owner": "operations-test", "costCenter": "CC-999",
                        "location": "westus2", "replicaCount": 2, "enableMonitoring": False,
                        "enableSemanticSearch": False, "enableMetadataSearch": True, "deployWorkload": True,
                        "customModel": {"modelId": "warehouse-v1"}}.items():
        if name in template["parameters"]:
            spec = template["parameters"][name]
            if name == "environment":
                value = "dev" if spec.get("defaultValue") == "prod" else "prod"
                if spec.get("allowedValues") and value not in spec["allowedValues"]:
                    value = next((v for v in spec["allowedValues"] if v != spec.get("defaultValue")), spec["allowedValues"][0])
            custom[name] = value
    if base.parent.name == "azure-cache-redis":
        custom.update(redisSku="Premium", redisFamily="P", redisCapacity=2)
    if base.parent.name == "sap-on-azure":
        custom["enableHa"] = False
    if base.parent.name == "app-configuration-feature-flags":
        custom["sku"] = "free"
    if base.parent.name == "secure-hybrid-network":
        custom["enableBgp"] = True
    if base.parent.name == "expressroute-vpn-coexist":
        custom["enableExpressRoute"] = True
    if base.parent.name == "sql-managed-instance":
        custom.update(sqlmiSku="BC_Gen5", sqlmiVcores=8)
    if base.parent.name == "write-through-redis-sql":
        custom["enableHighAvailability"] = False
    vary_governance_storage(base, custom)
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
        calls = pinned_modules(path / "main.bicep")
        if telemetry_wiring(variant) < len(calls):
            raise ValueError("AVM telemetry switch is disconnected")
        registry = read(Path(__file__).resolve().parents[2] / "catalog/avm-source-snapshot.json")["modules"]
        entries = {f"{m['source']}:{m['release']}": m for m in registry if m["language"] == "Bicep" and m.get("release")}
        starter = original.parent.relative_to(Path(__file__).resolve().parents[2]).as_posix()
        for pin, release in read(Path(__file__).with_name("compatibility-releases.json")).items():
            if starter in release["starters"]:
                entries[pin] = release
        # Some originals already call older public AVM releases for supporting resources.
        # Both builds restored those exact versions. Verify new calls against the reviewed registry snapshot.
        original_pins = set(pinned_modules(original / "main.bicep", required=False))
        new_calls = set(calls) - original_pins
        if not new_calls:
            raise ValueError("The variant adds no verified workload module")
        unknown = new_calls - entries.keys()
        if unknown:
            raise ValueError(f"Unreviewed AVM release for {starter}: {', '.join(sorted(unknown))}")
        kinds = {entries[call]["arm"].casefold() for call in new_calls if entries[call].get("arm")}
        profiles = read(Path(__file__).with_name("reviewed-settings.json"))
        for name in ("compute-reviewed-settings.json", "governance-storage-reviewed-settings.json"):
            extra_profiles = Path(__file__).with_name(name)
            if extra_profiles.is_file():
                profiles.update(read(extra_profiles))
        reviewed = {k.casefold(): v for k, v in profiles.items() if k.casefold() in kinds}
        for options in reviewed.values():
            print(options["note"])
        variant_snapshot = resolve_cluster_sku(make_compute_snapshot_readable(variant_arm))
        exercised = set()
        vault_tenant = "00000000-0000-0000-0000-000000000007" if starter == "security/azure-key-vault-advanced" else None
        for label, values in cases(base, original):
            reference = snapshot(cli, base_arm, values, label, tenant_id=vault_tenant)
            settings = dict(values, enableAvmTelemetry=True) if label == "custom" else values
            candidate = snapshot(cli, variant_snapshot, settings, label, tenant_id=vault_tenant)
            before = list(expand_compute_children(governance_storage_resources(original, reference["predictedResources"], values)))
            after = list(expand_compute_children(governance_storage_resources(original, candidate["predictedResources"], settings)))
            left = {r["id"]: expected_resource(r, reviewed) for r in before}
            right = {r["id"]: contract(r) for r in after}
            for resource in left.values():
                expected_compute_network(path.parent.name, resource, kinds)
                if starter == "networking/azure-bastion" and resource["type"].casefold() == "microsoft.network/bastionhosts":
                    for config in resource["properties"]["ipConfigurations"]:
                        if config["name"] == "ipconfig":
                            config["name"] = "IpConfAzureBastionSubnet"
            if len(left) != len(before) or len(right) != len(after):
                raise ValueError(f"{label}: multiple deployments write the same resource ID")
            children = {"microsoft.sql/servers": ("connectionPolicies", {"connectionType": "Default"}),
                        "microsoft.apicenter/services": ("workspaces", {"title": "Default workspace"})}
            for resource in before:
                kind = resource["type"].casefold()
                if kind in reviewed and kind in children:
                    child, properties = children[kind]
                    child_id = f"{resource['id']}/{child}/default"
                    left.setdefault(child_id, {"id": child_id, "name": resource["name"] + "/default",
                                    "type": resource["type"] + "/" + child, "properties": properties})
            exercised.update(r["type"].casefold() for r in candidate["predictedResources"])
            if left.keys() != right.keys():
                raise ValueError(f"{label}: resource identity differences {left.keys() ^ right.keys()}")
            for rid in left:
                if left[rid] != right[rid]:
                    raise ValueError(f"{label}: {rid} properties differ\noriginal={left[rid]}\nAVM={right[rid]}")
            if normalize(reference["outputs"]) != normalize(candidate["outputs"]):
                raise ValueError(f"{label}: output differences\noriginal={reference['outputs']}\nAVM={candidate['outputs']}")
            print(f"{path.parent.name} {label}: {len(left)} resources and {len(reference['outputs'])} outputs matched")
        if not kinds <= exercised:
            raise ValueError(f"No scenario deployed these AVM workloads: {sorted(kinds - exercised)}")
        if vault_tenant:
            try:
                snapshot(cli, variant_snapshot, {"tenantId": "00000000-0000-0000-0000-000000000099"},
                         "foreign-tenant", tenant_id=vault_tenant)
            except (ValueError, RuntimeError) as error:
                if "The vault tenantId must match the deployment subscription tenant." not in str(error):
                    raise
            else:
                raise ValueError("The advanced Key Vault accepted a different tenant ID")
            print("The advanced Key Vault rejected a different tenant ID")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("variant", type=Path)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    check(args.variant, args.bicep)
