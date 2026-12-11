"""Supply MongoDB Atlas control-plane phases for the Azure Bicep private endpoint deployment."""
import argparse
import ipaddress
import json
import os
from pathlib import Path
import re
import subprocess
import time
from urllib.parse import quote

REGIONS = {"eastus2":"US_EAST_2", "westeurope":"EUROPE_WEST"}
AZURE_ID = r"/subscriptions/[a-f0-9-]{36}/resourcegroups/[\w.()-]+/providers/microsoft\.network/"


class Atlas:
    def __init__(self):
        import requests
        self.session = requests.Session()
        token = self.session.post("https://cloud.mongodb.com/api/oauth/token", timeout=30,
                                  auth=(os.environ["ATLAS_CLIENT_ID"],os.environ["ATLAS_CLIENT_SECRET"]),
                                  data={"grant_type":"client_credentials"}, allow_redirects=False)
        token.raise_for_status()
        self.session.headers.update({"Authorization":"Bearer " + token.json()["access_token"],
                                     "Accept":"application/vnd.atlas.2025-03-12+json"})

    def __call__(self, method, path, body=None):
        with self.session.request(method, "https://cloud.mongodb.com/api/atlas/v2/" + path, json=body,
                                  timeout=45, allow_redirects=False) as response:
            if response.status_code not in (200,201,202,404,409):
                raise RuntimeError(f"Atlas {method} returned {response.status_code}")
            return response.status_code, response.json() if response.content else {}


def ok(request, method, path, body=None):
    status, result = request(method, path, body)
    if status not in (200,201,202):
        raise ValueError(f"Unexpected Atlas status {status} at {path}")
    return result


def until(read, ready, pause):
    for _ in range(180):
        item = read()
        if item.get("status") in ("FAILED","DELETING","DELETED","REJECTED") or item.get("stateName") == "DELETING" or item.get("errorMessage"):
            raise ValueError("Atlas resource failed or is being deleted.")
        if ready(item):
            return item
        pause(10)
    raise TimeoutError("Atlas is still provisioning. Rerun the same phase.")


def project_root(project, request):
    if not re.fullmatch("[a-f0-9]{24}", project):
        raise ValueError("Invalid Atlas project.")
    path = f"groups/{project}"
    access = ok(request, "GET", path + "/accessList?itemsPerPage=1")
    if access["results"] or access.get("totalCount", 0):
        raise ValueError("A dedicated Atlas project with an empty database IP access list is required.")
    return path


def prepare(project, cluster, region, tags, request, pause=time.sleep):
    if not re.fullmatch("[a-z][a-z0-9-]{1,29}", cluster) or region not in REGIONS:
        raise ValueError("Invalid cluster name or region.")
    root = project_root(project, request)
    path = root + "/clusters/" + cluster
    config = {"providerName":"AZURE", "regionName":REGIONS[region], "priority":7,
              "electableSpecs":{"instanceSize":"M10","nodeCount":3}}
    spec = {"name":cluster, "clusterType":"REPLICASET", "backupEnabled":True, "pitEnabled":True,
            "terminationProtectionEnabled":True, "replicationSpecs":[{"regionConfigs":[config]}],
            "tags":[{"key":k,"value":v} for k,v in sorted(tags.items())]}
    status, _ = request("GET", path)
    if status == 404:
        status, _ = request("POST", root + "/clusters", spec)
    if status not in (200,201,202,409):
        raise ValueError("Atlas did not accept the cluster.")
    record = until(lambda:ok(request, "GET", path), lambda x:x.get("stateName")=="IDLE", pause)
    replicas = record["replicationSpecs"]
    if (any(record.get(k) != spec[k] for k in ("name","clusterType","backupEnabled","pitEnabled","terminationProtectionEnabled"))
        or len(replicas) != 1 or len(replicas[0]["regionConfigs"]) != 1):
        raise ValueError("Existing Atlas cluster conflicts with the requested profile.")
    actual = replicas[0]["regionConfigs"][0]
    if (any(actual.get(k) != config[k] for k in ("regionName","providerName","priority"))
        or any(actual["electableSpecs"].get(k) != value for k,value in config["electableSpecs"].items())):
        raise ValueError("Atlas region or electable nodes differ from the profile.")
    collection = root + "/privateEndpoint/AZURE/endpointService"
    services = ok(request, "GET", collection)
    candidates = [s for s in services if s.get("regionName", "").lower() in (region,REGIONS[region].lower())]
    if len(candidates) > 1:
        raise ValueError("Multiple Atlas private endpoint services exist in this region.")
    if not candidates:
        service = ok(request, "POST", root + "/privateEndpoint/endpointService", {"providerName":"AZURE","region":region})
    else:
        service = candidates[0]
    if not re.fullmatch("[a-f0-9]{24}", service["id"]):
        raise ValueError("Invalid Atlas endpoint service ID.")
    service = until(lambda:ok(request,"GET",collection+"/"+service["id"]),
                    lambda s:s.get("status") in ("AVAILABLE","WAITING_FOR_USER") and bool(s.get("privateLinkServiceResourceId")),pause)
    resource = service["privateLinkServiceResourceId"]
    if not re.fullmatch(AZURE_ID + r"privatelinkservices/[\w.-]+", resource,re.I):
        raise ValueError("Invalid Atlas-managed Azure Private Link Service ARM ID.")
    return {"projectId":project,"cluster":cluster,"region":region,"serviceId":service["id"],
            "atlasServiceResourceId":resource,"atlasServiceName":service["privateLinkServiceName"]}


def bind(settings, endpoint_id, endpoint_ip, linked_service, request, pause=time.sleep):
    root = project_root(settings["projectId"],request)
    if (not re.fullmatch(AZURE_ID + r"privateendpoints/[\w.-]+", endpoint_id,re.I)
            or linked_service.casefold() != settings["atlasServiceResourceId"].casefold()
            or not re.fullmatch("[a-f0-9]{24}", settings["serviceId"])):
        raise ValueError("The Azure private endpoint is connected to a different Atlas service.")
    ip = ipaddress.IPv4Address(endpoint_ip)
    if not ip.is_private or ip.is_loopback or ip.is_link_local or ip.is_unspecified:
        raise ValueError("Expected a private IPv4 address on the endpoint NIC.")
    service = root + "/privateEndpoint/AZURE/endpointService/" + settings["serviceId"]
    binding = service + "/endpoint/" + quote(endpoint_id,safe="")
    status, _ = request("GET", binding)
    if status == 404:
        status, _ = request("POST", service + "/endpoint", {"cloudProvider":"AZURE","id":endpoint_id,"privateEndpointIPAddress":str(ip)})
    if status not in (200,201,202,409):
        raise ValueError("Atlas did not accept the Azure private endpoint.")
    result = until(lambda:ok(request,"GET",binding),lambda x:x.get("status")=="AVAILABLE",pause)
    if (result["privateEndpointResourceId"].casefold() != endpoint_id.casefold() or result["privateEndpointIPAddress"] != str(ip)):
        raise ValueError("Atlas returned a different private endpoint or IP address.")
    return {"projectId":settings["projectId"],"cluster":settings["cluster"],"serviceId":settings["serviceId"],
            "endpointId":endpoint_id,"endpointIp":str(ip)}


def azure(*args):
    return json.loads(subprocess.check_output(["az",*args,"-o","json"], text=True))


def discovery(receipt, request, pause=time.sleep):
    root = project_root(receipt["projectId"],request)
    cluster = receipt["cluster"]
    if not re.fullmatch("[a-z][a-z0-9-]{1,29}",cluster):
        raise ValueError("Invalid cluster name.")
    endpoint = receipt["endpointId"].casefold()
    for _ in range(90):
        record = ok(request,"GET",root + "/clusters/" + cluster)
        strings = record["connectionStrings"]
        matches = [entry["srvConnectionString"] for entry in strings.get("privateEndpoint",[]) if
                   any(e["providerName"] == "AZURE" and e["endpointId"].casefold() == endpoint for e in entry["endpoints"])]
        if len(matches) == 1:
            pattern = r"mongodb\+srv://[a-zA-Z0-9.-]+\.mongodb\.net/?"
            if not all(re.fullmatch(pattern,u) for u in [matches[0],strings["standardSrv"]]) or matches[0] == strings["standardSrv"]:
                raise ValueError("Missing distinct credential-free Atlas SRV names.")
            return {"privateSrv":matches[0],"publicSrv":strings["standardSrv"],"endpointIp":receipt["endpointIp"]}
        if len(matches) > 1:
            raise ValueError("Ambiguous Atlas endpoint-specific connection strings.")
        pause(5)
    raise TimeoutError("Atlas endpoint-specific SRV connection string is not yet available.")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    sub = cli.add_subparsers(dest="phase", required=True)
    p = sub.add_parser("prepare")
    for key in ("project","cluster","region","environment","owner","cost-center"):
        p.add_argument("--"+key,required=True)
    b = sub.add_parser("bind")
    b.add_argument("--settings",type=Path,required=True)
    b.add_argument("--endpoint-id",required=True)
    d = sub.add_parser("discover")
    d.add_argument("--receipt",type=Path,required=True)
    args = cli.parse_args()
    api = Atlas()
    if args.phase == "prepare":
        result = prepare(args.project,args.cluster,args.region,{"Environment":args.environment,"Workload":args.cluster,"ManagedBy":"Bicep",
                         "Owner":args.owner,"CostCenter":args.cost_center,"DataClassification":"Confidential"},api)
    elif args.phase == "bind":
        settings = json.loads(args.settings.read_text(encoding="utf-8-sig"))
        endpoint = azure("network","private-endpoint","show","--ids",args.endpoint_id)
        link, = endpoint["manualPrivateLinkServiceConnections"]
        interface, = endpoint["networkInterfaces"]
        nic = azure("network","nic","show","--ids",interface["id"])
        ip, = nic["ipConfigurations"]
        result = bind(settings,endpoint["id"],ip["privateIPAddress"],link["privateLinkServiceId"],api)
    else:
        result = discovery(json.loads(args.receipt.read_text(encoding="utf-8-sig")),api)
    print(json.dumps(result,indent=2))


if __name__ == "__main__":
    main()
