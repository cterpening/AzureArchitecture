"""Select Azure guests for one SUSE SAP landscape and build a credential-free inventory."""
import argparse
import ipaddress
import json
from pathlib import Path
import re
import shutil
import subprocess
from uuid import UUID

VM_TYPES = {"hana":"hana", "hana-secondary":"hana", "ascs":"ascs", "ers":"ascs", "pas":"app", "aas":"app"}
SHARE = re.compile(r"/subscriptions/([0-9a-f-]{36})/resourceGroups/([\w.-]+)/providers/Microsoft.Storage/storageAccounts/([a-z0-9]{3,24})/fileServices/default/shares/([a-z0-9][a-z0-9-]{1,61}[a-z0-9])", re.I)


def fields(record, expected):
    if set(record) != set(expected):
        raise ValueError("Unexpected or missing profile fields: " + str(set(record) ^ set(expected)))


def profile(data):
    fields(data, ("subscription","resourceGroup","region","sid","image","ha","hosts","mediaShareId","media"))
    UUID(data["subscription"])
    if (not re.fullmatch(r"[A-Za-z0-9_.()-]{1,90}", data["resourceGroup"]) or
        not re.fullmatch("[a-z0-9]+", data["region"]) or not re.fullmatch("[A-Z][A-Z0-9]{2}", data["sid"])):
        raise ValueError("Invalid Azure scope, location or SAP SID.")
    fields(data["image"], ("publisher","offer","sku"))
    if (data["image"]["publisher"].lower() != "suse" or "sap" not in data["image"]["offer"].lower() or
        not all(re.fullmatch("[A-Za-z0-9._-]+", x) for x in data["image"].values())):
        raise ValueError("Select the approved SUSE Linux Enterprise Server for SAP image.")
    if not SHARE.fullmatch(data["mediaShareId"]):
        raise ValueError("Expected an Azure Files share ARM ID.")
    if not data["media"] or any(not re.fullmatch(r"(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_-][A-Za-z0-9_.-]*", path)
                                or not re.fullmatch("[a-f0-9]{64}", digest) for path,digest in data["media"].items()):
        raise ValueError("Supply safe relative media paths and approved lowercase SHA-256 hashes.")
    if type(data["ha"]) is not bool:
        raise ValueError("Specify a boolean HA mode.")
    names, roles = set(), []
    for host in data["hosts"]:
        fields(host, ("vm","role","instance"))
        role, name = host["role"], host["vm"]
        tier = VM_TYPES.get(role)
        if not tier or not re.fullmatch("vm-"+tier+"-"+data["sid"].lower()+"-[0-9]+-[a-z0-9-]+", name):
            raise ValueError("VM selection must match its native starter SID and tier.")
        if name in names or not re.fullmatch("[0-9]{2}", host["instance"]):
            raise ValueError("Duplicate VM or invalid instance number.")
        names.add(name)
        roles.append(role)
    expected = ["hana","ascs","pas"] + (["hana-secondary","ers"] if data["ha"] else [])
    if sorted(r for r in roles if r != "aas") != sorted(expected):
        raise ValueError("Select one HANA, ASCS and PAS and the proper HA peers.")
    nums = {host["instance"] for host in data["hosts"] if VM_TYPES[host["role"]] == "hana"}
    if len(nums) != 1:
        raise ValueError("HANA replication peers must share an instance number.")
    return data


def vm_id(p, name):
    return f"/subscriptions/{p['subscription']}/resourceGroups/{p['resourceGroup']}/providers/Microsoft.Compute/virtualMachines/{name}"


def run_az(*args):
    return json.loads(subprocess.check_output([shutil.which("az") or "az", *args, "-o", "json", "--only-show-errors"], text=True))


def discover(p):
    result = []
    for h in p["hosts"]:
        vm = run_az("vm", "get-instance-view", "--ids", vm_id(p,h["vm"]))
        links = vm["networkProfile"]["networkInterfaces"]
        primary = links if len(links) == 1 else [n for n in links if n.get("primary")]
        if len(primary) != 1:
            raise ValueError("VM has no unique primary NIC.")
        nic = run_az("network", "nic", "show", "--ids", primary[0]["id"])
        result.append({"vm":vm, "nic":nic})
    return result


def inventory(p, exports):
    selected = {vm_id(p,h["vm"]).lower(): h for h in p["hosts"]}
    hosts, addresses = {}, set()
    for item in exports:
        vm, nic = item["vm"], item["nic"]
        h = selected.pop(vm["id"].lower(), None)
        if h is None or vm["location"].lower() != p["region"] or vm["provisioningState"] != "Succeeded":
            raise ValueError("Unexpected, duplicate or unprovisioned Azure VM.")
        power = [s.get("code", "") for s in vm.get("instanceView", {}).get("statuses", [])
                 if s.get("code", "").lower().startswith("powerstate/")]
        if [code.lower() for code in power] != ["powerstate/running"]:
            raise ValueError("The selected Azure VM must report a running power state.")
        storage = vm["storageProfile"]
        image = storage["imageReference"]
        if (storage["osDisk"]["osType"] != "Linux" or
            any(str(image.get(k,"")).lower() != v.lower() for k,v in p["image"].items())):
            raise ValueError("Guest does not use the approved SLES for SAP image.")
        links = vm["networkProfile"]["networkInterfaces"]
        primary = links if len(links) == 1 else [n for n in links if n.get("primary")]
        if len(primary) != 1 or primary[0]["id"].lower() != nic["id"].lower() or nic["virtualMachine"]["id"].lower() != vm["id"].lower():
            raise ValueError("The primary NIC and selected VM must reference each other.")
        ips = nic["ipConfigurations"]
        ips = ips if len(ips)==1 else [ip for ip in ips if ip.get("primary")]
        if len(ips)!=1 or ips[0].get("publicIPAddress"):
            raise ValueError("Select one private primary IP configuration.")
        address = ipaddress.IPv4Address(ips[0]["privateIPAddress"])
        host = vm["osProfile"]["computerName"].lower()
        private = any(address in ipaddress.ip_network(net) for net in ("10.0.0.0/8","172.16.0.0/12","192.168.0.0/16"))
        if not private or str(address) in addresses or host in hosts or not re.fullmatch("[a-z][a-z0-9-]{0,12}",host):
            raise ValueError("Require unique private addresses and SAP short hostnames (up to 13 characters).")
        addresses.add(str(address))
        version = image.get("exactVersion") or image.get("version")
        if not version or version.lower() == "latest":
            raise ValueError("Record the actually deployed image version for the selected guest.")
        hosts[host] = dict(h, id=vm["id"], vmGuid=str(UUID(vm["vmId"])), imageVersion=version, address=str(address))
    if selected:
        raise ValueError("Missing Azure VM evidence.")
    return {"sid":p["sid"], "ha":p["ha"], "region":p["region"], "hosts":hosts,
            "mediaShareId":p["mediaShareId"], "media":p["media"]}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--exports",type=Path,help="Sanitized az vm get-instance-view and az network nic show pairs")
    args = parser.parse_args()
    config = profile(json.loads(args.profile.read_text()))
    data = json.loads(args.exports.read_text()) if args.exports else discover(config)
    result = inventory(config,data)
    with args.output.open("x", encoding="utf-8") as stream:
        json.dump(result,stream,indent=2,sort_keys=True)
