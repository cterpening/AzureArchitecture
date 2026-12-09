"""Canonical forms shared by the Container Apps and AKS snapshot comparisons."""

from decimal import Decimal


def normalize_compute(resource):
    kind = resource["type"].lower()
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
        network = properties.get("networkProfile", {})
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
