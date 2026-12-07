"""Compile the Private Endpoint Hub and inspect DNS resource relationships."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import tempfile


def require(predicate, message):
    if not predicate:
        raise AssertionError(message)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]

    with tempfile.TemporaryDirectory(prefix="private-endpoint-hub-") as directory:
        output = Path(directory) / "main.json"
        result = subprocess.run(
            [args.bicep, "build", str(root / "main.bicep"), "--no-restore", "--outfile", str(output)],
            capture_output=True, text=True,
        )
        require(result.returncode == 0, result.stderr or result.stdout or "Bicep failed")
        warnings = re.findall(r"Warning ([^:]+):", result.stderr)
        require(set(warnings) <= {"no-hardcoded-env-urls"}, result.stderr)
        template = json.loads(output.read_text(encoding="utf-8-sig"))

    sample = json.loads((root / "parameters.example.json").read_text(encoding="utf-8-sig"))["parameters"]
    for name, default in (
        ("enableDnsResolver", True), ("enableEndpointDnsZoneGroups", False), ("enableDnsOutboundEndpoint", False)
    ):
        require(template["parameters"][name]["defaultValue"] is sample[name]["value"] is default,
                f"{name}: changed an existing deployment default")

    variables = template["variables"]
    resources = template["resources"]
    groups = [resource for resource in resources if resource["type"].endswith("/privateDnsZoneGroups")]
    require(len(groups) == 2, "Expected one DNS group per endpoint")
    configs = [group["properties"]["privateDnsZoneConfigs"][0]["name"] for group in groups]
    require(set(configs) == {"blob", "vault"}, "Expected Blob and Key Vault DNS group configs")
    mapping = {
        "blob": ("blobDnsZoneIndex", "privatelink.blob.core.windows.net", "storageName"),
        "vault": ("keyVaultDnsZoneIndex", "privatelink.vaultcore.azure.net", "keyVaultName"),
    }
    for group in groups:
        require(group["condition"] == "[parameters('enableEndpointDnsZoneGroups')]",
                "Private DNS groups must be opt-in")
        entries = group["properties"]["privateDnsZoneConfigs"]
        require(len(entries) == 1, "Each endpoint DNS group should have exactly one zone")
        config = entries[0]
        index, zone_name, parent = mapping[config["name"]]
        require(variables["privateDnsZones"][variables[index]] == zone_name, f"Wrong {parent} zone")
        zone = config["properties"]["privateDnsZoneId"]
        expected_zone = f"[resourceId('Microsoft.Network/privateDnsZones', variables('privateDnsZones')[variables('{index}')])]"
        require(zone == expected_zone and zone in group["dependsOn"], "Group must use and wait for its named zone")
        require(any("Microsoft.Network/privateEndpoints" in dep and f"variables('{parent}')" in dep
                    for dep in group["dependsOn"]), f"Group must wait for {parent} endpoint")

    outbound = [resource for resource in resources if resource["type"].endswith("/dnsResolvers/outboundEndpoints")]
    require(len(outbound) == 1, "Expected an optional resolver outbound endpoint")
    resource = outbound[0]
    require(resource["condition"] == "[and(parameters('enableDnsResolver'), parameters('enableDnsOutboundEndpoint'))]",
            "Outbound endpoint requires both opt-in and an enabled resolver")
    require("/subnets/snet-dns-outbound" in resource["properties"]["subnet"]["id"],
            "Outbound endpoint must use the dedicated subnet")
    require(any("Microsoft.Network/dnsResolvers" in dep for dep in resource["dependsOn"]),
            "Outbound endpoint must wait for its resolver")
    require(not any("dnsForwardingRulesets" in item["type"] for item in resources),
            "Update the forwarding contract if rulesets are added")
    print("Private Endpoint Hub Bicep checks passed: DNS group targets, dependencies, and resolver opt-in.")


if __name__ == "__main__":
    main()
