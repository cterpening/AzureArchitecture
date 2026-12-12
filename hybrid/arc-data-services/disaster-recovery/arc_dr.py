"""Provision a direct-mode Arc SQL MI pair and initiate a checked, planned role transition."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import time
from uuid import UUID

ROOT = Path(__file__).resolve().parent
API = "2026-01-01"
AZ = shutil.which("az") or "az"
CLUSTER = re.compile(r"/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft.Kubernetes/connectedClusters/[^/]+", re.I)
LABEL = r"[a-z0-9](?:[a-z0-9-]{0,59}[a-z0-9])?"
HOST = r"(?:tcp:)?[a-zA-Z0-9.-]+,[1-9]\d{0,4}"


def require(value, message):
    if not value:
        raise ValueError(message)


def validate(t):
    p, s = t["primary"], t["secondary"]
    require(t["syncMode"] in ("sync", "async") and t["primaryLicense"] in ("BasePrice", "LicenseIncluded"),
            "Select a supported sync mode and a billable primary license.")
    require(re.fullmatch(LABEL, t["group"]) and re.fullmatch(HOST, t["clientEndpoint"]), "Invalid group or endpoint.")
    for site in (p, s):
        require(str(UUID(site["subscription"])) == site["subscription"].lower(), "Invalid subscription.")
        require(re.fullmatch(r"[\w.()-]+", site["resourceGroup"]), "Invalid group name.")
        prefix = f"/subscriptions/{site['subscription']}/resourceGroups/{site['resourceGroup']}/providers/"
        require(re.fullmatch(re.escape(prefix) + r"Microsoft\.ExtendedLocation/customLocations/" + LABEL,
                             site["customLocation"], re.I), "Custom location outside selected site.")
        for field in ("controller", "instance", "storageClass", "backupClass"):
            require(re.fullmatch(LABEL, site[field]), "Invalid " + field)
        require(re.fullmatch(r"[A-Za-z0-9_-]+", site["server"]) and re.fullmatch(HOST, site["sqlEndpoint"]),
                "Invalid SQL witness server or endpoint.")
    require(p["subscription"].lower() == s["subscription"].lower(), "Use one subscription for the direct-mode group.")
    for key in ("customLocation", "instance", "sqlEndpoint", "server"):
        require(p[key].lower() != s[key].lower(), "Sites must have distinct " + key)
    res = t["resources"]
    require(isinstance(res["cores"], int) and res["cores"] >= 2, "Invalid cores.")
    for key in ("memory", "data", "datalogs", "logs", "backups"):
        require(re.fullmatch(r"[1-9]\d*Gi", res[key]), "Invalid size for " + key)
    require(re.fullmatch(r"[A-Za-z0-9_]+", res["collation"]), "Invalid collation.")


def arm_id(site, kind, name):
    return f"/subscriptions/{site['subscription']}/resourceGroups/{site['resourceGroup']}/providers/Microsoft.AzureArcData/{kind}/{name}"


def az(*args, optional=False):
    result = subprocess.run([AZ, *args, "--output", "json", "--only-show-errors"], capture_output=True, text=True)
    if result.returncode:
        # An authorization or network error must never authorize a create.
        if optional and re.search(r"\b(ResourceNotFound|NotFound)\b", result.stderr):
            return None
        raise RuntimeError(result.stderr.strip())
    return json.loads(result.stdout) if result.stdout.strip() else None


def get(path, *, version=API, optional=False):
    return az("rest", "--method", "get", "--url", f"https://management.azure.com{path}?api-version={version}", optional=optional)


def sites(t):
    clusters = []
    for site in (t["primary"], t["secondary"]):
        ctrl = get(arm_id(site, "dataControllers", site["controller"]))
        loc = get(site["customLocation"], version="2021-08-15")
        require(ctrl["properties"]["provisioningState"].lower() == "succeeded"
                and ctrl["extendedLocation"]["name"].lower() == site["customLocation"].lower()
                and loc["properties"]["provisioningState"].lower() == "succeeded", "Controller or custom location mismatch.")
        cluster = loc["properties"]["hostResourceId"]
        require(CLUSTER.fullmatch(cluster), "Custom location is not backed by Arc-enabled Kubernetes.")
        clusters.append(cluster.lower())
    require(clusters[0] != clusters[1], "The two custom locations point to one cluster.")


def instances(t):
    for role in ("primary", "secondary"):
        site = t[role]
        mi = get(arm_id(site, "sqlManagedInstances", site["instance"]))
        props = mi["properties"]
        required_license = t["primaryLicense"] if role == "primary" else "DisasterRecovery"
        require(mi["extendedLocation"]["name"].lower() == site["customLocation"].lower() and
                props["provisioningState"].lower() == "succeeded" and props["licenseType"] == required_license and
                mi["sku"]["tier"] == "BusinessCritical" and props["k8sRaw"]["spec"]["replicas"] == 3,
                f"Unexpected {role} instance state, location, tier, replicas or original license.")


def create(t, role):
    site, res = t[role], t["resources"]
    require(not get(arm_id(site, "sqlManagedInstances", site["instance"]), optional=True),
            "Instance already exists. Creation requires a fresh name.")
    require(os.environ.get("AZDATA_PASSWORD"), "Supply the SQL administrator password through AZDATA_PASSWORD.")
    args = ["sql", "mi-arc", "create", "--name", site["instance"], "--resource-group", site["resourceGroup"],
            "--subscription", site["subscription"], "--custom-location", site["customLocation"].rsplit("/", 1)[1], "--tier", "bc",
            "--replicas", "3", "--license-type", t["primaryLicense"] if role == "primary" else "DisasterRecovery",
            "--service-type", "LoadBalancer", "--cores-request", str(res["cores"]), "--cores-limit", str(res["cores"]),
            "--memory-request", res["memory"], "--memory-limit", res["memory"], "--collation", res["collation"]]
    for volume in ("data", "datalogs", "logs", "backups"):
        storage = site["backupClass" if volume == "backups" else "storageClass"]
        args.extend(["--storage-class-" + volume, storage, "--volume-size-" + volume, res[volume]])
    az(*args)


def group_args(t):
    primary = t["primary"]
    return ["--name", t["group"], "--mi", primary["instance"], "--resource-group", primary["resourceGroup"],
            "--subscription", primary["subscription"]]


def ps(script, *args):
    result = subprocess.run(["pwsh", "-NoProfile", "-File", str(ROOT / script), *args],
                            capture_output=True, text=True)
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or result.stdout.strip())
    return json.loads(result.stdout)


def group_lists(t):
    return [get(arm_id(t[role], "sqlManagedInstances", t[role]["instance"]) + "/failoverGroups") for role in ("primary", "secondary")]


def verify_link(t, group):
    partner = t["secondary"]
    partner_id = arm_id(partner, "sqlManagedInstances", partner["instance"])
    require(group["name"].split("/")[-1].lower() == t["group"].lower() and
            group["properties"]["partnerManagedInstanceId"].lower() == partner_id.lower(), "Unexpected failover group or partner.")


def join(t):
    instances(t)
    primary_groups, secondary_groups = group_lists(t)
    require(not primary_groups.get("nextLink") and not secondary_groups.get("nextLink"), "Inspect all existing failover groups.")
    if primary_groups["value"] or secondary_groups["value"]:
        raise ValueError("An existing or partially configured group must be inspected before creating a group.")
    s = t["secondary"]
    empty = ps("Get-GroupRole.ps1", "-SqlEndpoint", s["sqlEndpoint"], "-ExpectedServer", s["server"], "-CheckEmpty")
    require(empty["userDatabases"] == 0, "Secondary contains databases and cannot be seeded.")
    az("sql", "instance-failover-group-arc", "create", *group_args(t), "--partner-mi", s["instance"],
       "--partner-resource-group", s["resourceGroup"], "--partner-sync-mode", t["syncMode"])


def roles(t):
    records = []
    for site in (t["primary"], t["secondary"]):
        record = ps("Get-GroupRole.ps1", "-SqlEndpoint", site["sqlEndpoint"], "-ExpectedServer", site["server"], "-Group", t["group"])
        require(record["health"] == "HEALTHY" and record["group"].lower() == t["group"].lower()
                and record["server"].lower() == site["server"].lower(), "Unhealthy or mismatched distributed replica.")
        records.append(record["role"])
    return records


def planned(t, marker, timeout):
    p, s = t["primary"], t["secondary"]
    link = get(arm_id(p, "sqlManagedInstances", p["instance"]) + "/failoverGroups/" + t["group"])
    verify_link(t, link)
    state = roles(t)
    before, after = ["PRIMARY", "SECONDARY"], ["SECONDARY", "PRIMARY"]
    if state == before:
        ps("Invoke-ClientProbe.ps1", "-Phase", "Commit", "-ClientEndpoint", t["clientEndpoint"],
           "-ExpectedServer", p["server"], "-Marker", str(marker))
        az("sql", "instance-failover-group-arc", "update", *group_args(t), "--role", "secondary")
    else:
        require(state == after, "Role pair is ambiguous. Inspect both sites.")
    end = time.monotonic() + timeout
    last_error = "Roles have not converged."
    while time.monotonic() < end:
        try:
            if roles(t) == after:
                return ps("Invoke-ClientProbe.ps1", "-Phase", "Reconnect", "-ClientEndpoint", t["clientEndpoint"],
                          "-ExpectedServer", s["server"], "-Marker", str(marker))
        except (ValueError, RuntimeError) as exc:
            last_error = str(exc)
        time.sleep(5)
    raise TimeoutError(f"Check roles and client routing, then rerun with the same marker. {last_error}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("create-primary", "create-secondary", "join", "planned-failover"))
    parser.add_argument("topology", type=Path)
    parser.add_argument("--marker", type=UUID)
    parser.add_argument("--timeout", type=int, default=600)
    args = parser.parse_args()
    t = json.loads(args.topology.read_text(encoding="utf-8-sig"))
    validate(t)
    sites(t)
    if args.action.startswith("create-"):
        create(t, args.action.split("-")[1])
    elif args.action == "join":
        join(t)
    else:
        require(args.marker and args.timeout > 0, "Provide the unique drill marker and a positive timeout.")
        print(json.dumps(planned(t, args.marker, args.timeout)))


if __name__ == "__main__":
    main()
