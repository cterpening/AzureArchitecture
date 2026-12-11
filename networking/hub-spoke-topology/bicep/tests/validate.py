"""Offline regression checks for the Hub-spoke Bicep starter (stdlib only)."""
import argparse
import copy
import ipaddress
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FIREWALL = "[parameters('enableFirewall')]"
SPOKE_COUNT = "[length(parameters('spokes'))]"


def require(predicate, message):
    if not predicate:
        raise AssertionError(message)


def cli(binary, *args, allow_notice=False):
    result = subprocess.run([binary, *map(str, args)], capture_output=True, text=True)
    if result.returncode:
        raise RuntimeError(result.stderr or result.stdout)
    if not allow_notice and "warning" in result.stderr.casefold():
        raise RuntimeError(result.stderr)


def parameters(binary, directory, sample, name):
    source = directory / f"{name}.json"
    bicepparam = directory / f"{name}.bicepparam"
    output = directory / f"{name}.roundtrip.json"
    source.write_text(json.dumps(sample), encoding="utf-8")
    cli(binary, "decompile-params", source, "--bicep-file", directory / "main.bicep",
        "--outfile", bicepparam, allow_notice=True)
    cli(binary, "build-params", bicepparam, "--no-restore", "--outfile", output)
    require(json.loads(output.read_text(encoding="utf-8"))["parameters"] == sample["parameters"],
            f"{name}: Bicep parameter round trip changed the sample")


def check_networks(sample):
    p = {k: v["value"] for k, v in sample["parameters"].items()}
    hub = ipaddress.ip_network(p["hubAddressSpace"])
    hub_subnets = [ipaddress.ip_network(p[k]) for k in (
        "gatewaySubnetPrefix", "azureFirewallSubnetPrefix",
        "azureBastionSubnetPrefix", "sharedServicesSubnetPrefix")]
    require(all(s.subnet_of(hub) for s in hub_subnets), "Reserved/shared subnet outside the hub")
    require(not any(a.overlaps(b) for i, a in enumerate(hub_subnets) for b in hub_subnets[i+1:]),
            "Hub subnets overlap")
    require(len(p["spokes"]) == 2, "Expected two sample spokes")
    networks = [hub]
    for s in p["spokes"]:
        vnet, subnet = ipaddress.ip_network(s["addressSpace"]), ipaddress.ip_network(s["subnetPrefix"])
        require(subnet.subnet_of(vnet), f"{s['name']}: workload subnet outside the spoke")
        require(not any(vnet.overlaps(n) for n in networks), f"{s['name']}: VNet CIDR overlap")
        networks.append(vnet)


def check_template(template, sample):
    p = template["parameters"]
    require(p["enableFirewall"]["defaultValue"] is True, "The template's existing firewall default changed")
    require(sample["parameters"]["enableFirewall"]["value"] is True,
            "The checked-in sample's existing firewall default changed")
    require(all(p[key]["defaultValue"] is sample["parameters"][key]["value"] is False
                for key in ("enableGatewayTransit", "allowGatewayTransitToSpokes", "enableResourceLock")),
            "Gateway transit and resource lock should be opt-in in template and sample")
    resources = template["resources"]
    vnets = [r for r in resources if r["type"] == "Microsoft.Network/virtualNetworks"]
    require(len(vnets) == 2 and sum("copy" in r for r in vnets) == 1, "Expected hub and spoke VNet loop")
    peers = [r for r in resources if r["type"].endswith("/virtualNetworkPeerings")]
    require({r["copy"]["name"] for r in peers} == {"hubToSpokePeerings", "spokeToHubPeerings"},
            "Expected a peering loop in both directions")
    for resource in peers:
        deps = resource.get("dependsOn", [])
        require(resource["copy"]["count"] == SPOKE_COUNT, "Peering loop must cover every spoke")
        require(any("resourceId('Microsoft.Network/virtualNetworks', parameters('hubVnetName'))" in d
                    for d in deps), "Peering must wait for the hub VNet")
        require(any("resourceId('Microsoft.Network/virtualNetworks', parameters('spokes')[copyIndex()].vnetName)" in d
                    for d in deps), "Peering must wait for the corresponding spoke VNet")
    for kind in ("azureFirewalls", "publicIPAddresses", "routeTables"):
        found = [r for r in resources if r["type"] == f"Microsoft.Network/{kind}"]
        require(len(found) == 1 and found[0].get("condition") == FIREWALL,
                f"{kind} must be gated by enableFirewall in the generated template")
    require(not any(r["type"].endswith(("/bastionHosts", "/virtualNetworkGateways")) for r in resources),
            "Bastion/gateway are documented as reserved subnets only")


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--bicep", default="bicep", help="Bicep CLI executable")
    args = ap.parse_args()
    sample = json.loads((ROOT / "parameters.example.json").read_text(encoding="utf-8-sig"))
    with tempfile.TemporaryDirectory(prefix="hub-spoke-bicep-") as tmp:
        d = Path(tmp) / "bicep"
        d.mkdir()
        shutil.copyfile(ROOT.parent / "direct-peering.bicep", d.parent / "direct-peering.bicep")
        shutil.copyfile(ROOT / "main.bicep", d / "main.bicep")
        template = d / "main.json"
        cli(args.bicep, "build", d / "main.bicep", "--no-restore", "--outfile", template)
        check_networks(sample)
        check_template(json.loads(template.read_text(encoding="utf-8-sig")), sample)
        parameters(args.bicep, d, sample, "default")
        no_firewall = copy.deepcopy(sample)
        no_firewall["parameters"]["enableFirewall"]["value"] = False
        parameters(args.bicep, d, no_firewall, "no-firewall")
    print("Bicep checks passed: warning-free build, two-spoke sample and peering, conditional firewall, and both parameter round trips.")


if __name__ == "__main__":
    main()
