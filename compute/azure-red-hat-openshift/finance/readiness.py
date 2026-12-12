"""Validate read-only ARM exports from a private ARO site and the adjoining platform services."""
import argparse
from ipaddress import ip_address
import json
from pathlib import Path


def require(value, text):
    if not value:
        raise ValueError(text)


def private_link(props):
    return any(p.get("properties", p).get("privateLinkServiceConnectionState", {}).get("status") == "Approved"
               for p in props.get("privateEndpointConnections", []))


def validate(cluster, spoke, routes, peers, firewall, registry, vault):
    c, v, f = cluster["properties"], spoke["properties"], firewall["properties"]
    require(c.get("provisioningState") == "Succeeded" and c["apiserverProfile"]["visibility"] == "Private" and
            bool(c["ingressProfiles"]) and all(i["visibility"] == "Private" for i in c["ingressProfiles"]),
            "Both the API and application ingress must be private on a provisioned ARO cluster.")
    require(c["clusterProfile"].get("fipsValidatedModules") == "Enabled" and c["networkProfile"].get("outboundType") == "UserDefinedRouting",
            "Enable FIPS-validated modules and user-defined routing.")
    subnet_ids = {c["masterProfile"]["subnetId"].lower(), *(p["subnetId"].lower() for p in c["workerProfiles"])}
    associated = {s["id"].lower() for s in v["subnets"] if s["properties"].get("routeTable", {}).get("id", "").lower() == routes["id"].lower()}
    require(len(subnet_ids) >= 2 and subnet_ids <= associated, "Every ARO control-plane and worker subnet must use the inspected firewall route.")
    next_hops = [r["properties"] for r in routes["properties"]["routes"] if r["properties"]["addressPrefix"] == "0.0.0.0/0"]
    firewall_ips = {ip_address(conf["properties"]["privateIPAddress"]) for conf in f["ipConfigurations"] if conf["properties"].get("privateIPAddress")}
    require(len(next_hops) == 1 and next_hops[0]["nextHopType"] == "VirtualAppliance" and ip_address(next_hops[0]["nextHopIpAddress"]) in firewall_ips,
            "The default next hop must be a private IP of the actual hub firewall.")
    hubs = {conf["properties"]["subnet"]["id"].rsplit("/subnets/", 1)[0].lower() for conf in f["ipConfigurations"] if conf["properties"].get("subnet")}
    require(len(hubs) == 1, "Resolve the inspected firewall's hub VNet.")
    hub, = hubs
    expected = {(spoke["id"].lower(), hub), (hub, spoke["id"].lower())}
    observed = {(p["id"].lower().split("/virtualnetworkpeerings/")[0], p["properties"]["remoteVirtualNetwork"]["id"].lower()) for p in peers
                if p["properties"]["peeringState"] == "Connected" and p["properties"]["allowForwardedTraffic"] and p["properties"]["allowVirtualNetworkAccess"]}
    require(expected <= observed, "The chosen hub and spoke require connected and forwarding-enabled peerings in both directions.")
    r, k = registry["properties"], vault["properties"]
    require(registry["sku"]["name"] == "Premium" and r.get("publicNetworkAccess") == "Disabled" and
            not r.get("adminUserEnabled") and private_link(r), "The workload registry must be Premium with private access and admin credentials disabled.")
    require(k["sku"]["name"].lower() == "premium" and k.get("publicNetworkAccess") == "Disabled" and
            k.get("enableRbacAuthorization") and k.get("enablePurgeProtection") and private_link(k),
            "Use a private RBAC-enabled Premium Key Vault with purge protection.")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("exports", type=Path, help="Directory of cluster, spoke, routes, peers, firewall, registry and vault JSON exports.")
    path = p.parse_args().exports
    validate(*(json.loads((path / f"{n}.json").read_text(encoding="utf-8-sig"))
               for n in ("cluster", "spoke", "routes", "peers", "firewall", "registry", "vault")))
    print("Verified private ARO, both routed subnets, two-way hub forwarding and private Premium registry and vault.")
