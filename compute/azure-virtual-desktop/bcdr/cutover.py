"""Move the pilot desktop feed between warm AVD pools during a controlled recovery drill."""

import argparse
from contextlib import closing
import hashlib
import json
import os
from pathlib import Path
import sqlite3
import tempfile

from uuid import NAMESPACE_URL, UUID, uuid5

import requests


BASE = "https://management.azure.com"
AVD = "2024-04-03"
RBAC = "2022-04-01"
USER_ROLE = "1d18fff3-a72a-46b5-b4a9-0b38a3cd7e63"


class Arm:
    def __init__(self, token):
        self.session = requests.Session()
        self.session.headers["Authorization"] = "Bearer " + token

    def request(self, method, path, version, *, body=None, missing=False):
        if not path.lower().startswith("/subscriptions/"):
            raise ValueError("Expected a subscription resource ID")
        url = BASE + path + ("&" if "?" in path else "?") + "api-version=" + version
        result = self.session.request(method, url, json=body, timeout=35, allow_redirects=False)
        if missing and result.status_code == 404:
            return None
        if not 200 <= result.status_code < 300:
            raise RuntimeError(f"{method} {path} returned {result.status_code}: {result.text[:700]}")
        return result.json() if result.content else {}

    def rows(self, path, version):
        page = self.request("GET", path, version)
        while True:
            yield from page["value"]
            url = page.get("nextLink")
            if not url:
                return
            if not url.startswith(BASE + "/subscriptions/"):
                raise ValueError("Unexpected ARM nextLink")
            response = self.session.get(url, timeout=35, allow_redirects=False)
            if response.status_code != 200:
                raise RuntimeError(f"ARM next page returned {response.status_code}")
            page = response.json()


def assignment(site, group):
    name = uuid5(NAMESPACE_URL, (site["app"] + "/" + group + "/" + USER_ROLE).casefold())
    return site["app"] + "/providers/Microsoft.Authorization/roleAssignments/" + str(name)


def set_drain(arm, host, enabled):
    if host["properties"]["allowNewSession"] != (not enabled):
        arm.request("PATCH", host["id"], AVD, body={"properties": {"allowNewSession": not enabled}})


def cutover(arm, plan, target):
    group = str(UUID(plan["groupId"]))
    source = "secondary" if target == "primary" else "primary"
    src, dest = plan[source], plan[target]
    if src["pool"].casefold() == dest["pool"].casefold() or src["app"].casefold() == dest["app"].casefold():
        raise ValueError("The drill requires distinct pools and application groups")
    ready = [host for host in arm.rows(dest["pool"] + "/sessionHosts", AVD) if host["properties"]["status"] == "Available"]
    if not ready:
        raise RuntimeError("The destination has no Available session host. The existing feed is still active.")
    source_hosts = list(arm.rows(src["pool"] + "/sessionHosts", AVD))
    for host in source_hosts:
        set_drain(arm, host, True)
    if any(host["properties"]["allowNewSession"] for host in arm.rows(src["pool"] + "/sessionHosts", AVD)):
        raise RuntimeError("The source drain update is pending; rerun the drill.")
    if list(arm.rows(src["pool"] + "/userSessions", AVD)):
        raise RuntimeError("Users still have sessions in the drained source pool. Sign out, verify profile flush, then rerun.")
    old = assignment(src, group)
    new = assignment(dest, group)
    if arm.request("GET", old, RBAC, missing=True):
        arm.request("DELETE", old, RBAC, missing=True)
    if arm.request("GET", old, RBAC, missing=True):
        raise RuntimeError("The old assignment removal is pending; rerun the drill.")
    for host in ready:
        set_drain(arm, host, False)
    if not arm.request("GET", new, RBAC, missing=True):
        subscription = dest["app"].split("/")[2]
        role = f"/subscriptions/{subscription}/providers/Microsoft.Authorization/roleDefinitions/{USER_ROLE}"
        arm.request("PUT", new, RBAC, body={"properties": {"principalId": group, "principalType": "Group", "roleDefinitionId": role}})
    record = arm.request("GET", new, RBAC, missing=True)
    if not record or record["properties"]["principalId"].lower() != group:
        raise RuntimeError("The destination assignment is pending. Rerun the drill and refresh the feed.")
    return {"active": target, "pool": dest["pool"], "applicationGroup": dest["app"], "availableHosts": len(ready)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("config", type=Path)
    parser.add_argument("target", choices=["primary", "secondary"])
    args = parser.parse_args()
    token = os.environ.get("ARM_ACCESS_TOKEN")
    if not token:
        parser.error("Supply an ARM_ACCESS_TOKEN from the authorized recovery identity")
    plan = json.loads(args.config.read_text(encoding="utf-8-sig"))
    key = hashlib.sha256((plan["primary"]["pool"] + plan["secondary"]["pool"]).lower().encode()).hexdigest()
    with closing(sqlite3.connect(Path(tempfile.gettempdir()) / f"avd-dr-{key}.sqlite", timeout=1)) as lock:
        lock.execute("BEGIN IMMEDIATE")
        result = cutover(Arm(token), plan, args.target)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
