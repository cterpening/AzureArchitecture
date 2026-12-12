"""Read a specific Skytap Power VM and verify its approved identity and capacity."""
import argparse
import json
import os
import re



def inspect(get, environment_id, vm_id, name, region, guest, storage_mb):
    if not all(re.fullmatch(r"[0-9]+", str(i)) for i in (environment_id, vm_id)) or storage_mb < 1:
        raise ValueError("Environment and VM IDs must be numeric and required disk capacity positive.")
    base = f"/v2/configurations/{environment_id}"
    environment = get(base + ".json")
    vm = get(base + f"/vms/{vm_id}.json")
    hardware = vm["hardware"]
    if (str(environment["id"]), environment["region"], str(vm["id"]), vm["name"]) != (environment_id, region, vm_id, name):
        raise ValueError("The selected VM or region differs from the approved inventory.")
    if hardware.get("architecture", "").lower() != "power" or hardware["guestOS"] != guest:
        raise ValueError("VM architecture or guest OS differs from the target profile.")
    disks = [{"id": x["id"], "sizeMiB": int(x["size"])} for x in hardware["disks"]]
    if not disks or len({d["id"] for d in disks}) != len(disks) or any(d["sizeMiB"] <= 0 for d in disks) or sum(d["sizeMiB"] for d in disks) < storage_mb:
        raise ValueError("Provisioned disks do not satisfy the source capacity requirement.")
    return {"environmentId": environment_id, "vmId": vm_id, "name": name, "region": region, "guestOS": guest,
            "runstate": vm["runstate"], "cpu": hardware["cpus"], "memoryMiB": hardware["ram"], "disks": disks}


if __name__ == "__main__":
    import requests
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("environment_id")
    parser.add_argument("vm_id")
    parser.add_argument("name")
    parser.add_argument("region")
    parser.add_argument("guest_os", help="Exact guestOS value of the approved regional Power template")
    parser.add_argument("required_disk_mib", type=int)
    args = parser.parse_args()
    with requests.Session() as session:
        session.auth = (os.environ["SKYTAP_USER"], os.environ["SKYTAP_API_TOKEN"])
        session.headers["Accept"] = "application/json"
        def get(path):
            response = session.get("https://cloud.skytap.com" + path, allow_redirects=False, timeout=30)
            if response.status_code != 200:
                raise RuntimeError(f"Skytap inventory GET returned {response.status_code}")
            return response.json()
        result = inspect(get, args.environment_id, args.vm_id, args.name, args.region, args.guest_os, args.required_disk_mib)
    print(json.dumps(result, indent=2))
