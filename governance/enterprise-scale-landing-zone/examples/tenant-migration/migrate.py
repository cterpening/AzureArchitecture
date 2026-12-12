"""Move one create-only pilot object through a sidecar and gate the sample client's route."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import sqlite3
import subprocess
from urllib.error import HTTPError
from urllib.parse import urlencode, urlsplit
from urllib.request import Request, urlopen
from uuid import UUID, uuid4

READER = "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1"
CONTRIBUTOR = "ba92f5b4-2d11-453d-a403-e96b0029c9fe"
ARM = "https://management.azure.com"


def check(value, error):
    if not value:
        raise ValueError(error)


def validate(sites):
    a, before, after, b = (sites[k] for k in ("source", "sidecarBefore", "sidecarAfter", "destination"))
    for entry in (a, before, after, b):
        for k in ("tenant", "subscription", "ownerGroup"):
            UUID(entry[k])
        prefix = f"/subscriptions/{entry['subscription']}/resourceGroups/{entry['resourceGroup']}/providers/"
        match = re.fullmatch(re.escape(prefix) + r"Microsoft\.Storage/storageAccounts/([a-z0-9]{3,24})/blobServices/default/containers/pilot",
                             entry["containerId"], re.I)
        check(match and entry["blobUrl"] == f"https://{match.group(1)}.blob.core.windows.net/pilot/pilot.json",
              "Pilot container and blob address disagree.")
        if entry["appId"]:
            UUID(entry["appPrincipal"])
            app = re.fullmatch(re.escape(prefix) + r"Microsoft\.Web/sites/([a-z0-9-]+)", entry["appId"], re.I)
            endpoint = urlsplit(entry["endpoint"])
            check(app and endpoint.scheme == "https" and endpoint.netloc.endswith(".azurewebsites.net")
                  and endpoint.path == "/canary" and not (endpoint.query or endpoint.fragment or endpoint.username or endpoint.password),
                  "Unrecognized app endpoint.")
        else:
            check(not entry["endpoint"] and not entry["appPrincipal"], "Sidecar must contain only pilot data.")
    check(a["appId"] and b["appId"] and not before["appId"] and not after["appId"], "Unexpected deployment profiles.")
    check(a["tenant"] == before["tenant"] and b["tenant"] == after["tenant"] and a["tenant"] != b["tenant"],
          "Source and destination must belong to different directories.")
    check(before["containerId"].lower() == after["containerId"].lower()
          and len({a["subscription"], before["subscription"], b["subscription"]}) == 3, "Sidecar subscription or retained storage ID mismatch.")
    check(a["ownerGroup"] != b["ownerGroup"] and a["appPrincipal"] != b["appPrincipal"]
          and before["ownerGroup"] != after["ownerGroup"], "Map ownership and workload identity to new directory objects.")


def http(method, url, *, headers=None, content=None):
    with urlopen(Request(url, method=method, headers=headers or {}, data=content), timeout=25) as response:
        value = response.read(65537)
        check(len(value) <= 65536, "Pilot payload exceeds 64 KiB.")
        return value


class Azure:
    def cli(self, site, *args):
        env = dict(os.environ, AZURE_CONFIG_DIR=site["cliConfig"])
        result = subprocess.run([shutil.which("az") or "az", *args, "--subscription", site["subscription"],
                                 "--output", "json", "--only-show-errors"], env=env, capture_output=True, text=True)
        if result.returncode:
            raise RuntimeError(result.stderr.strip())
        return json.loads(result.stdout)

    def rest(self, site, url):
        return self.cli(site, "rest", "--method", "get", "--url", url)

    def inventory(self, s):
        account = self.cli(s, "account", "show")
        check(account["id"].lower() == s["subscription"] and account["tenantId"].lower() == s["tenant"],
              "Subscription or active tenant mismatch.")
        group = self.rest(s, "https://graph.microsoft.com/v1.0/groups/" + s["ownerGroup"] + "?" + urlencode({"$select": "id,securityEnabled"}))
        check(group["id"].lower() == s["ownerGroup"] and group["securityEnabled"], "Owner must be a security group in this tenant.")
        container = self.rest(s, ARM + s["containerId"] + "?api-version=2023-05-01")
        check(container["id"].lower() == s["containerId"].lower() and container["properties"].get("publicAccess", "None") == "None",
              "Expected a private pilot container.")
        account_id = s["containerId"].split("/blobServices/")[0]
        properties = self.rest(s, ARM + account_id + "?api-version=2023-05-01")["properties"]
        check(properties.get("allowSharedKeyAccess") is False and properties.get("allowBlobPublicAccess") is False,
              "Pilot storage must require identity authorization.")
        expected = {(s["ownerGroup"], CONTRIBUTOR, "Group")}
        if s["appId"]:
            app = self.rest(s, ARM + s["appId"] + "?api-version=2023-12-01")
            identity = app["identity"]
            check(identity["type"] == "SystemAssigned" and identity["tenantId"].lower() == s["tenant"]
                  and identity["principalId"].lower() == s["appPrincipal"] and app["properties"]["httpsOnly"]
                  and urlsplit(s["endpoint"]).hostname == app["properties"]["defaultHostName"].lower(), "App identity or TLS endpoint mismatch.")
            expected.add((s["appPrincipal"], READER, "ServicePrincipal"))
        identities = {x[0] for x in expected}
        actual = set()
        bindings = []
        url = ARM + s["containerId"] + "/providers/Microsoft.Authorization/roleAssignments?" + urlencode(
            {"api-version": "2022-04-01", "$filter": "atScope()"})
        while url:
            check(urlsplit(url).netloc == "management.azure.com", "Unrecognized Azure role pagination.")
            page = self.rest(s, url)
            for item in page["value"]:
                props = item["properties"]
                identity = props["principalId"].lower()
                scope = props["scope"].lower()
                role = props["roleDefinitionId"].rsplit("/", 1)[-1].lower()
                if scope == s["containerId"].lower():
                    check(not props.get("condition"), "Conditional RBAC assignments require independent review.")
                    actual.add((identity, role, props["principalType"]))
                    bindings.append({"principal": identity, "role": role, "scope": props["scope"]})
                elif identity in identities:
                    raise ValueError("A mapped pilot identity also has an inherited role.")
            url = page.get("nextLink")
        check(actual == expected, "Direct data-plane roles differ from the approved mapping.")
        return {"tenant": s["tenant"], "subscription": s["subscription"], "container": s["containerId"],
                "app": s["appId"], "owner": s["ownerGroup"], "workload": s["appPrincipal"], "bindings": bindings}

    def data(self, s, method, raw=None):
        token = self.cli(s, "account", "get-access-token", "--resource", "https://storage.azure.com/")
        check(token["tenant"].lower() == s["tenant"] and token["subscription"].lower() == s["subscription"],
              "Storage token belongs to another boundary.")
        headers = {"Authorization": "Bearer " + token["accessToken"], "x-ms-version": "2023-11-03"}
        if method == "PUT":
            headers.update({"If-None-Match": "*", "x-ms-blob-type": "BlockBlob", "Content-Type": "application/json"})
        return http(method, s["blobUrl"], headers=headers, content=raw)

    def call(self, s, challenge):
        return json.loads(http("GET", s["endpoint"] + "?" + urlencode({"challenge": challenge})))

    def canary(self, site, raw):
        nonce = str(uuid4())
        proof = self.call(site, nonce)
        values = json.loads(raw)["values"]
        check(proof == {"challenge": nonce, "tenant": site["tenant"], "principal": site["appPrincipal"], "sha256": digest(raw),
                        "count": len(values), "sum": sum(values)}, "Canary identity, transformed data or challenge mismatch.")
        return proof


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def copy_once(azure, site, raw):
    try:
        azure.data(site, "PUT", raw)
    except HTTPError as error:
        if error.code not in (409, 412):
            raise
    check(azure.data(site, "GET") == raw, "Existing target data differs; choose a fresh pilot.")


def workflow(action, sites, journal, azure):
    validate(sites)
    source, before, after, dest = (sites[k] for k in ("source", "sidecarBefore", "sidecarAfter", "destination"))
    fingerprint = digest(json.dumps({n: {k: v for k, v in site.items() if k != "cliConfig"} for n, site in sites.items()},
                                    sort_keys=True).encode())
    db = sqlite3.connect(journal, timeout=30)
    try:
        db.execute("CREATE TABLE IF NOT EXISTS pilot (id INTEGER PRIMARY KEY CHECK(id=1), topology TEXT, checksum TEXT, routed TEXT, restored INTEGER)")
        db.execute("BEGIN IMMEDIATE")
        state = db.execute("SELECT topology,checksum,routed,restored FROM pilot WHERE id=1").fetchone()
        if state:
            check(state[0] == fingerprint, "Journal belongs to a different topology or mapping.")
        if action == "inventory":
            return [azure.inventory(s) for s in (source, dest)]
        if action == "stage":
            check(not state or (not state[3] and state[2] == "source"), "Pilot already restored.")
            azure.inventory(source)
            azure.inventory(before)
            raw = azure.data(source, "GET")
            proof = azure.canary(source, raw)
            check(not state or state[1] == digest(raw), "Source changed after staging.")
            copy_once(azure, before, raw)
            db.execute("INSERT OR IGNORE INTO pilot VALUES (1,?,?,?,0)", (fingerprint, digest(raw), "source"))
        else:
            check(state, "Stage a verified source and sidecar first.")
            if action == "restore":
                azure.inventory(after)
                azure.inventory(dest)
                raw = azure.data(after, "GET")
                check(digest(raw) == state[1], "Transferred sidecar data differs.")
                copy_once(azure, dest, raw)
                proof = azure.canary(dest, raw)
                db.execute("UPDATE pilot SET restored=1 WHERE id=1")
            else:
                target = {"cutover": "destination", "rollback": "source", "client": state[2]}[action]
                check(action == "client" or state[3], "Verify the destination before changing the client route.")
                site = sites[target]
                azure.inventory(site)
                raw = azure.data(site, "GET")
                check(digest(raw) == state[1], "Target data changed since staging.")
                proof = azure.canary(site, raw)
                if action != "client":
                    db.execute("UPDATE pilot SET routed=? WHERE id=1", (target,))
        db.commit()
        return proof
    finally:
        db.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("inventory", "stage", "restore", "cutover", "client", "rollback"))
    parser.add_argument("topology", type=Path)
    parser.add_argument("--journal", type=Path, required=True)
    args = parser.parse_args()
    entries = json.loads(args.topology.read_text(encoding="utf-8-sig"))
    print(json.dumps(workflow(args.action, entries, args.journal, Azure()), indent=2))
