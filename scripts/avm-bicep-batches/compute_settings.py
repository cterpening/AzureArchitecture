"""Canonical forms shared by the Container Apps and AKS snapshot comparisons."""

from decimal import Decimal
import json


def make_compute_snapshot_readable(compiled_path):
    """Expose only the synthetic VM username to the offline snapshot evaluator.

    Both pinned AVMs declare adminUsername as securestring. Bicep snapshot
    otherwise emits an unevaluated parameter expression for it. Work on a copy
    of the already compiled temporary template, retain its original parameter
    wiring, and leave all passwords and other secure parameters untouched.
    """
    published = {
        ("Virtual Machines", "18256671874075368463"): "microsoft.compute/virtualmachines",
        ("Virtual Machine Scale Sets", "7862671559079745791"): "microsoft.compute/virtualmachinescalesets",
    }
    document = json.loads(compiled_path.read_text(encoding="utf-8-sig"))
    changed = False

    def visit(template):
        nonlocal changed
        entries = template.get("resources", [])
        resources = list(entries.values()) if isinstance(entries, dict) else entries
        for resource in resources:
            if resource["type"].casefold() != "microsoft.resources/deployments":
                continue
            deployment = resource["properties"]
            child = deployment.get("template")
            if not child:
                continue
            metadata = child.get("metadata", {})
            key = (metadata.get("name"), metadata.get("_generator", {}).get("templateHash"))
            if key in published and "adminUsername" in deployment.get("parameters", {}):
                children = child["resources"]
                children = children.values() if isinstance(children, dict) else children
                if any(entry["type"].casefold() == published[key] for entry in children):
                    parameter = child["parameters"]["adminUsername"]
                    if parameter["type"].casefold() == "securestring":
                        parameter["type"] = "string"
                        changed = True
            visit(child)

    visit(document)
    if not changed:
        return compiled_path
    snapshot = compiled_path.with_name(compiled_path.stem + "-synthetic-username.json")
    snapshot.write_text(json.dumps(document), encoding="utf-8")
    return snapshot


def expand_compute_children(resources):
    """Compare a load balancer's inline and separately deployed backend pools."""
    emitted = set()
    standalone = {
        resource["id"]: resource for resource in resources
        if resource["type"].casefold() == "microsoft.network/loadbalancers/backendaddresspools"
    }
    for resource in resources:
        if resource["type"].casefold() == "microsoft.network/loadbalancers":
            parent = dict(resource, properties=dict(resource.get("properties", {})))
            pools = parent["properties"].pop("backendAddressPools", [])
            yield parent
            for pool in pools:
                child_id = resource["id"] + "/backendAddressPools/" + pool["name"]
                if child_id in emitted:
                    raise ValueError(f"Duplicate load balancer pool {child_id}")
                # The Network API allows the parent to register a pool by
                # name and a child deployment to set that pool's attributes.
                if child_id in standalone:
                    fields = standalone[child_id].get("properties", {})
                    if any(fields.get(k) != v for k, v in pool.get("properties", {}).items()):
                        raise ValueError(f"Conflicting load balancer pool properties at {child_id}")
                    continue
                emitted.add(child_id)
                yield {
                    "apiVersion": resource["apiVersion"], "id": child_id,
                    "name": resource["name"] + "/" + pool["name"],
                    "type": resource["type"] + "/backendAddressPools",
                    "properties": pool.get("properties", {}),
                }
        else:
            yield resource


def normalize_compute(resource):
    kind = resource["type"].lower()
    if kind == "microsoft.compute/virtualmachinescalesets":
        profile = resource["properties"].get("virtualMachineProfile", {})
        if (profile.get("securityProfile") or {}).get("securityType") == "":
            del profile["securityProfile"]["securityType"]
            if not profile["securityProfile"]:
                profile.pop("securityProfile")
        for nic in profile.get("networkProfile", {}).get("networkInterfaceConfigurations", []):
            nic.setdefault("properties", {}).setdefault("enableAcceleratedNetworking", False)
        if os := profile.get("osProfile"):
            linux = os.setdefault("linuxConfiguration", {})
            linux.setdefault("disablePasswordAuthentication", False)
            linux.setdefault("provisionVMAgent", True)
            linux.setdefault("ssh", {"publicKeys": []})
            if linux.get("disablePasswordAuthentication") and os.get("adminPassword") == "":
                os.pop("adminPassword")
        return
    if kind == "microsoft.compute/virtualmachines":
        properties = resource["properties"]
        if properties.get("securityProfile") == {}:
            properties.pop("securityProfile")
        disk = (properties.get("storageProfile") or {}).get("osDisk")
        if disk and "linuxConfiguration" in properties.get("osProfile", {}):
            disk.setdefault("osType", "Linux")
            disk.setdefault("name", resource["name"] + "-disk-os-01")
            if not disk.get("diffDiskSettings"):
                disk.setdefault("deleteOption", "Detach")
            linux = properties["osProfile"]["linuxConfiguration"]
            linux.setdefault("ssh", {"publicKeys": []})
            if linux.get("disablePasswordAuthentication") and properties["osProfile"].get("adminPassword") == "":
                properties["osProfile"].pop("adminPassword")
        nics = (properties.get("networkProfile") or {}).get("networkInterfaces", [])
        for nic in nics:
            nic.setdefault("properties", {}).setdefault("deleteOption", "Detach")
            if len(nics) == 1:
                nic["properties"].setdefault("primary", True)
        return
    if kind == "microsoft.network/loadbalancers":
        properties = resource["properties"]
        for frontend in properties.get("frontendIPConfigurations", []):
            frontend.setdefault("zones", [])
            options = frontend.setdefault("properties", {})
            options.setdefault("privateIPAddressVersion", "IPv4")
            if options.get("subnet"):
                options.setdefault("privateIPAllocationMethod", "Dynamic")
        properties.setdefault("loadBalancingRules", [])
        properties.setdefault("probes", [])
        for probe in properties.get("probes", []):
            options = probe["properties"]
            options.setdefault("noHealthyBackendsBehavior", "AllProbedDown")
            options.setdefault("probeThreshold", 1)
        for rule in properties.get("loadBalancingRules", []):
            options = rule["properties"]
            for key in ("disableOutboundSnat", "enableFloatingIP", "enableTcpReset"):
                options.setdefault(key, False)
            options.setdefault("idleTimeoutInMinutes", 4)
            options.setdefault("loadDistribution", "Default")
        return
    if kind == "microsoft.network/loadbalancers/backendaddresspools":
        resource["properties"].setdefault("tunnelInterfaces", [])
        return
    if kind == "microsoft.network/networkinterfaces":
        properties = resource["properties"]
        for key in ("auxiliaryMode", "auxiliarySku"):
            properties.setdefault(key, "None")
        for key in ("disableTcpStateTracking", "enableAcceleratedNetworking", "enableIPForwarding"):
            properties.setdefault(key, False)
        configurations = properties.get("ipConfigurations") or []
        if len(configurations) == 1:
            configurations[0].setdefault("properties", {}).setdefault("primary", True)
        return
    if kind == "microsoft.batch/batchaccounts":
        resource["properties"].setdefault("encryption", {"keySource": "Microsoft.Batch"})
        return
    if kind == "microsoft.containerservice/managedclusters":
        properties = resource["properties"]
        # AKS allocates its node resource group using the parent group, cluster
        # name and region when no custom node group is requested.
        group = resource["id"].split("/")[4]
        properties.setdefault("nodeResourceGroup", f"MC_{group}_{resource['name']}_{resource['location']}")
        for pool in properties.get("agentPoolProfiles") or []:
            if pool.get("type", "VirtualMachineScaleSets") != "VirtualMachines":
                pool.setdefault("availabilityZones", [])
                pool.setdefault("enableAutoScaling", False)
                pool.setdefault("count", 1)
            for key in ("enableEncryptionAtHost", "enableFIPS", "enableNodePublicIP", "enableUltraSSD"):
                pool.setdefault(key, False)
            for key, value in (("osType", "Linux"), ("scaleDownMode", "Delete"), ("scaleSetEvictionPolicy", "Delete")):
                pool.setdefault(key, value)
        provider = (properties.get("addonProfiles") or {}).get("azureKeyvaultSecretsProvider", {})
        if provider.get("enabled") and (provider.get("config") or {}).get("enableSecretRotation") == "true":
            provider["config"].setdefault("rotationPollInterval", "2m")
        azure_policy = (properties.get("addonProfiles") or {}).get("azurepolicy") or {}
        if azure_policy.get("enabled"):
            azure_policy.setdefault("config", {}).setdefault("version", "v2")
        gateway = (properties.get("addonProfiles") or {}).get("ingressApplicationGateway") or {}
        gateway_config = gateway.get("config") or {}
        if gateway.get("enabled") and "applicationGatewayId" in gateway_config:
            gateway_config.setdefault("effectiveApplicationGatewayId", gateway_config["applicationGatewayId"])
        network = properties.setdefault("networkProfile", {})
        if network.get("outboundType", "loadBalancer") == "loadBalancer":
            profile = network.setdefault("loadBalancerProfile", {})
            profile.setdefault("allocatedOutboundPorts", 0)
            profile.setdefault("idleTimeoutInMinutes", 30)
            profile.setdefault("backendPoolType", "NodeIPConfiguration")
        return
    if kind == "microsoft.app/managedenvironments":
        # The pinned AVM requests this name for the Azure-managed infrastructure
        # resource group. The variant documentation calls out this explicit choice.
        resource["properties"].setdefault("infrastructureResourceGroup", ("ME_" + resource["name"])[:63])
        return
    if kind not in {"microsoft.app/jobs", "microsoft.app/containerapps"}:
        return
    properties = resource.get("properties", {})
    if kind == "microsoft.app/containerapps":
        # The newer ARM API names the same Container Apps environment reference
        # environmentId. A differing ID still fails comparison.
        if "managedEnvironmentId" in properties and "environmentId" not in properties:
            properties["environmentId"] = properties.pop("managedEnvironmentId")
        config = properties.get("configuration", {})
        if ingress := config.get("ingress"):
            ingress.setdefault("allowInsecure", False)
            ingress.setdefault("clientCertificateMode", "ignore")
            ingress.setdefault("exposedPort", 0)
            ingress.setdefault("stickySessions", {"affinity": "none"})
            ingress.setdefault("transport", "auto")
    # Container Apps accepts CPU quantities in decimal cores. Some published
    # module interfaces take them as strings; original templates use numbers.
    template = properties.get("template", {})
    for field in ("containers", "initContainers"):
        for container in template.get(field) or []:
            limits = container.get("resources", {})
            if "cpu" in limits:
                limits["cpu"] = str(Decimal(str(limits["cpu"])).normalize())
