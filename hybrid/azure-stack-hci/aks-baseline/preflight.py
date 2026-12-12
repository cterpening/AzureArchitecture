"""Check an Azure Local logical network export before reserving Kubernetes control and service addresses."""
import argparse
import ipaddress
import json
from pathlib import Path

def verify(network,site,control,workers):
    if str(network["id"]).lower()!=site["logical_network_id"].lower() or network["extendedLocation"]["name"].lower()!=site["custom_location_id"].lower():
        raise ValueError("The logical network and custom location must match the requested site.")
    lan=ipaddress.IPv4Network(site["subnet"])
    if lan.prefixlen!=24 or any(lan.overlaps(ipaddress.ip_network(v)) for v in ["10.244.0.0/16","10.96.0.0/12"]):
        raise ValueError("Use a /24 LAN disjoint from pod and service networks.")
    subnets=[s["properties"] for s in network["properties"]["subnets"]]
    matching=[s for s in subnets if str(lan) in [s.get("addressPrefix"),*s.get("addressPrefixes",[])]]
    if len(matching)!=1 or matching[0].get("ipAllocationMethod","").lower()!="static":
        raise ValueError("One static subnet must match the configured LAN.")
    if control not in (3,5) or workers<3: raise ValueError("Use quorum control-plane size and at least three workers.")
    usable=set()
    for pool in matching[0].get("ipPools",[]):
        start,end=map(ipaddress.IPv4Address,[pool["start"],pool["end"]])
        if start not in lan or end not in lan or int(start)>int(end):
            raise ValueError("Invalid logical network VM range.")
        values=set(range(int(start),int(end)+1))
        if usable & values: raise ValueError("VM ranges overlap.")
        usable.update(values)
    reserved={int(lan[8]),*range(int(lan[193]),int(lan[222])+1),int(lan.network_address),int(lan.broadcast_address)}
    routes=matching[0].get("routeTable",{}).get("routes",[])
    gateways={int(ipaddress.IPv4Address(route["properties"]["nextHopIpAddress"])) for route in routes if route.get("properties",{}).get("nextHopIpAddress")}
    if reserved & gateways: raise ValueError("The gateway conflicts with a reserved service or control-plane address.")
    reserved.update(gateways)
    if usable & reserved: raise ValueError("The VM pool overlaps a gateway, control-plane VIP or service address.")
    if len(usable)<control+workers+1: raise ValueError("Insufficient VM addresses for nodes and a maintenance replacement.")
    return str(lan[8]),f"{lan[193]}-{lan[222]}"

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("logical_network_export",type=Path)
    parser.add_argument("terraform_inputs",type=Path)
    args=parser.parse_args()
    inputs=json.loads(args.terraform_inputs.read_text(encoding="utf-8-sig"))
    exported=json.loads(args.logical_network_export.read_text(encoding="utf-8-sig"))
    control,addresses=verify(exported,inputs["site"],inputs.get("control_planes",3),inputs.get("worker_count",3))
    print(f"Available within the exported configuration: control plane {control}; application addresses {addresses}. Check DHCP, external assignments and remaining physical capacity with the site owner.")
