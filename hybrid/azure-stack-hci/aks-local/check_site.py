"""Check an exported Azure Local site before creating a workload cluster."""
import argparse
from ipaddress import IPv4Address, IPv4Network
import json
from pathlib import Path


def check(location, network, endpoint, reserved=()):
    for obj, kind in ((location, "microsoft.extendedlocation/customlocations"),
                      (network, "microsoft.azurestackhci/logicalnetworks")):
        if obj["type"].lower() != kind or obj["properties"].get("provisioningState") != "Succeeded":
            raise ValueError("Site resources must be provisioned and have the expected ARM type")
    if network["extendedLocation"]["name"].lower() != location["id"].lower():
        raise ValueError("Logical network belongs to another custom location")
    ip = IPv4Address(endpoint)
    if any(ip in IPv4Network(value, strict=False) for value in reserved):
        raise ValueError("Address overlaps a supplied reservation")
    candidates = []
    for item in network["properties"]["subnets"]:
        subnet = item["properties"]
        if subnet.get("ipAllocationMethod", "").lower() != "static":
            continue
        cidr = IPv4Network(subnet["addressPrefix"])
        if ip not in cidr or ip in (cidr.network_address, cidr.broadcast_address):
            continue
        candidates.append(cidr)
    if len(candidates) != 1:
        raise ValueError("The control-plane address needs exactly one matching static logical subnet")
    return {"customLocation": location["id"], "logicalNetwork": network["id"],
            "prefix": str(candidates[0]), "controlPlaneIP": str(ip)}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("custom_location", type=Path)
    parser.add_argument("logical_network", type=Path)
    parser.add_argument("endpoint")
    parser.add_argument("--reserved", action="append", default=[], help="An occupied IPv4 address or CIDR from site IPAM")
    args = parser.parse_args()
    location = json.loads(args.custom_location.read_text(encoding="utf-8-sig"))
    network = json.loads(args.logical_network.read_text(encoding="utf-8-sig"))
    print(json.dumps(check(location, network, args.endpoint, args.reserved), indent=2))
