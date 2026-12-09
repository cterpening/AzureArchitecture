"""Effective Azure service defaults for the governance and storage snapshots."""

import re


def example_governance_storage(base):
    """Use the Moodle starter's checked-in example resource IDs for its snapshot."""
    if base.parent.name != "moodle-netapp-files":
        return {}
    sample = (base / "example.bicepparam").read_text(encoding="utf-8-sig")
    return {key: {"value": literal} for key, literal in re.findall(
        r"^param (\w+) = '([^'\r\n]*)'$", sample, re.M
    )}


def governance_storage_resources(base, resources, inputs):
    """Check the storage SKU, and compare inline hub subnets as ARM children."""
    if base.parent.name in {"acr-tasks", "acr-premium", "container-registry-geo-replication"}:
        check_registry(base.parent.name, resources, inputs)
    if base.parent.name == "data-lake-with-azure-data-lake-storage":
        accounts = [resource for resource in resources
                    if resource["type"].lower() == "microsoft.storage/storageaccounts"]
        expected_sku = "Standard_" + inputs.get("storageReplicationType", "LRS")
        if len(accounts) != 1 or accounts[0]["sku"]["name"] != expected_sku:
            raise ValueError(f"The Data Lake storage account must deploy the SKU {expected_sku}")
        if accounts[0]["properties"].get("isHnsEnabled") is not True:
            raise ValueError("The Gen2 Data Lake requires hierarchical namespace")
        blob_services = [resource for resource in resources
                         if resource["type"].lower() == "microsoft.storage/storageaccounts/blobservices"]
        if len(blob_services) != 1 or blob_services[0]["properties"].get("isVersioningEnabled"):
            raise ValueError("The Gen2 Data Lake requires one blob service with versioning disabled")
        for policy in ("deleteRetentionPolicy", "containerDeleteRetentionPolicy"):
            if blob_services[0]["properties"].get(policy) != {"enabled": True, "days": 7}:
                raise ValueError(f"The Data Lake requires seven-day {policy}")
    if base.parent.name not in {"enterprise-scale-landing-zone", "ipv6-dual-stack"}:
        return resources
    expanded = []
    for resource in resources:
        kind = resource["type"].lower()
        if kind == "microsoft.network/virtualnetworks":
            props = dict(resource["properties"])
            props.setdefault("enableDdosProtection", False)
            props.setdefault("privateEndpointVNetPolicies", "Disabled")
            subnets = props.pop("subnets", [])
            expanded.append(dict(resource, properties=props))
            for subnet in subnets:
                name = subnet["name"]
                expanded.append(dict(subnet, id=f"{resource['id']}/subnets/{name}",
                                     name=f"{resource['name']}/{name}",
                                     type=resource["type"] + "/subnets", apiVersion=resource["apiVersion"]))
        else:
            expanded.append(resource)
    for resource in expanded:
        if resource["type"].lower() == "microsoft.network/virtualnetworks/subnets":
            resource["properties"].setdefault("serviceEndpoints", [])
            resource["properties"].setdefault("delegations", [])
    return expanded


def check_registry(starter, resources, inputs):
    registries = [r for r in resources if r["type"].lower() == "microsoft.containerregistry/registries"]
    if len(registries) != 1:
        raise ValueError("The deployment must create one registry")
    registry = registries[0]
    if starter == "acr-tasks":
        tasks = [r for r in resources if r["type"].lower() == "microsoft.containerregistry/registries/tasks"]
        if registry["sku"]["name"] != "Standard" or len(tasks) != 1:
            raise ValueError("ACR Tasks requires a Standard registry and one build task")
        props = tasks[0]["properties"]
        if (props["step"]["dockerFilePath"] != "hello-world.dockerfile"
                or props["step"]["contextPath"] != "https://github.com/Azure-Samples/acr-tasks.git"
                or props["trigger"]["timerTriggers"][0]["schedule"] != "0 2 * * *"):
            raise ValueError("The daily build must use the Dockerfile in the Azure Samples repository")
        return
    locations = [r["location"] for r in resources
                 if r["type"].lower() == "microsoft.containerregistry/registries/replications"]
    if starter == "acr-premium":
        expected = inputs.get("geoReplicationLocations", ["westus2", "northeurope"])
    else:
        expected = inputs.get("replicationLocations", ["westus2", "westeurope"])
        props = registry["properties"]
        network = "Enabled" if inputs.get("publicNetworkAccessEnabled", True) else "Disabled"
        if props["publicNetworkAccess"] != network or props["encryption"]["status"] != "enabled":
            raise ValueError("The geo-replicated registry must preserve public access selection and key encryption")
        if (props["policies"]["retentionPolicy"] != {"status": "enabled", "days": 7}
                or props["policies"]["softDeletePolicy"]["status"] != "disabled"):
            raise ValueError("Geo-replication requires seven-day manifest retention and soft delete disabled")
    if registry["sku"]["name"] != "Premium" or sorted(locations) != sorted(expected):
        raise ValueError("The Premium registry must deploy only the selected replica regions")


def normalize_governance_storage(resource):
    resource_type = resource["type"].casefold()
    props = resource["properties"]
    if resource_type == "microsoft.authorization/policyassignments":
        props.setdefault("enforcementMode", "Default")
        # Policy enforcement is global. ARM persists the location with an identity.
        if resource.get("identity", {}).get("type") == ["None"]:
            resource.pop("identity")
        if not resource.get("identity"):
            resource.pop("location", None)
    elif resource_type == "microsoft.dataprotection/backupvaults":
        props.setdefault("monitoringSettings", {}).setdefault(
            "azureMonitorAlertSettings", {}
        ).setdefault("alertsForAllJobFailures", "Enabled")
        props.setdefault("securitySettings", {})
    elif resource_type == "microsoft.network/natgateways":
        props.setdefault("idleTimeoutInMinutes", 4)
        for addresses in ("publicIpPrefixes", "publicIpPrefixesV6", "publicIpAddressesV6"):
            props.setdefault(addresses, [])
    elif resource_type == "microsoft.kubernetesconfiguration/extensions":
        # An empty extension scope leaves the release and target namespaces unset.
        if props.get("scope") == {}:
            props.pop("scope")
    elif resource_type == "microsoft.kubernetesconfiguration/fluxconfigurations":
        props.setdefault("suspend", False)
    elif resource_type == "microsoft.containerregistry/registries/tasks":
        props.setdefault("status", "Enabled")
        props.setdefault("timeout", 3600)
    elif resource_type == "microsoft.containerregistry/registries":
        props.setdefault("anonymousPullEnabled", False)
        props.setdefault("dataEndpointEnabled", False)
        props.setdefault("networkRuleBypassOptions", "AzureServices")
        props.setdefault("networkRuleBypassAllowedForTasks", False)
        policies = props.setdefault("policies", {})
        policies.setdefault("azureADAuthenticationAsArmPolicy", {"status": "enabled"})
        policies.setdefault("softDeletePolicy", {"status": "disabled", "retentionDays": 7})
        if resource["sku"]["name"] == "Premium":
            props.setdefault("zoneRedundancy", "Enabled")
            policies.setdefault("exportPolicy", {"status": "enabled"})
            policies.setdefault("quarantinePolicy", {"status": "disabled"})
            policies.setdefault("trustPolicy", {"type": "Notary", "status": "disabled"})
            policies.setdefault("retentionPolicy", {"status": "disabled", "days": 7})
    elif resource_type == "microsoft.storage/storageaccounts/blobservices/containers":
        props.setdefault("metadata", {})
    elif resource_type == "microsoft.storage/storageaccounts":
        props.setdefault("defaultToOAuthAuthentication", False)
        props.setdefault("isSftpEnabled", False)
        if props.get("isNfsV3Enabled") == "":
            props["isNfsV3Enabled"] = False
        props.setdefault("isNfsV3Enabled", False)
        if props.get("customDomain") == {"name": "", "useSubDomainName": False}:
            props.pop("customDomain")
        if resource.get("kind") == "StorageV2" and resource.get("sku", {}).get("name", "").startswith("Standard"):
            props.setdefault("accessTier", "Hot")
        encryption = props.setdefault("encryption", {})
        encryption.setdefault("keySource", "Microsoft.Storage")
        if encryption.get("identity") == {}:
            encryption.pop("identity")
        services = encryption.setdefault("services", {})
        for service in ("blob", "file", "queue", "table"):
            services.setdefault(service, {}).setdefault("enabled", True)


def vary_governance_storage(base, custom):
    if base.parent.name == "management-groups":
        custom["workload"] = "snapshot"
    elif base.parent.name == "azure-sandbox":
        public_key = (base.parents[2] / "scripts/fixtures/terraform-test.pub").read_text().strip()
        custom["modules"] = {"applicationNetwork": True, "bastion": True, "linuxJumpbox": True,
                             "linuxWorkload": True, "sshPublicKey": public_key}
    elif base.parent.name == "azure-arc":
        custom.update(enableGitops=True, gitopsRepoUrl="https://example.org/platform.git")
    elif base.parent.name == "data-lake-with-azure-data-lake-storage":
        custom.update(storageReplicationType="GZRS", storageAccessTier="Cool",
                      containerNames=["ingest", "published"])
    elif base.parent.name == "enterprise-scale-landing-zone":
        custom.update(hubVnetCidr="10.45.0.0/16", gatewaySubnetCidr="10.45.0.0/27",
                      firewallSubnetCidr="10.45.1.0/26")
    elif base.parent.name == "acr-premium":
        custom.update(geoReplicationLocations=[])
    elif base.parent.name == "acr-tasks":
        custom.update(workload="daily-image", location="westus2")
    elif base.parent.name == "container-registry-geo-replication":
        custom.update(replicationLocations=["northeurope"], publicNetworkAccessEnabled=False,
                      logRetentionDays=61)
