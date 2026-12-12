"""Create an Entra-joined Windows 365 ANC and policy and verify their provisioning status."""
import argparse
from contextlib import closing, contextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import sqlite3
import tempfile
import time
from urllib.parse import quote
from uuid import UUID

import requests


ENDPOINT = "https://graph.microsoft.com/v1.0/deviceManagement/virtualEndpoint/"
ANC = "onPremisesConnections"
POLICIES = "provisioningPolicies"


class Graph:
    def __init__(self, token, *, beta=False):
        self.endpoint = ENDPOINT.replace("/v1.0/", "/beta/") if beta else ENDPOINT
        self.session = requests.Session()
        self.session.headers["Authorization"] = "Bearer " + token

    def request(self, method, path, body=None):
        url = path if path.startswith(self.endpoint) else self.endpoint + path
        if not url.startswith(self.endpoint) or "://" in url[len(self.endpoint):]:
            raise ValueError("Unexpected Graph page URL")
        for attempt in range(4):
            response = self.session.request(method, url, json=body, timeout=45, allow_redirects=False)
            if method != "GET" or response.status_code not in (429, 503) or attempt == 3:
                break
            retry = response.headers.get("Retry-After", "")
            time.sleep(min(60, int(retry)) if retry.isdigit() else 2 ** attempt)
        if not 200 <= response.status_code < 300:
            try:
                detail = response.json()["error"]["message"]
            except (ValueError, KeyError, TypeError):
                detail = response.reason
            raise RuntimeError(f"Graph {method} returned {response.status_code}: {detail}")
        return response.json() if response.content else {}

    def rows(self, path):
        while path:
            page = self.request("GET", path)
            yield from page["value"]
            path = page.get("@odata.nextLink")
            if path and not path.startswith(self.endpoint):
                raise ValueError("Unexpected Graph pagination origin or path")


def assert_subset(want, actual):
    """Ignore service-generated fields, but require exactly the configured network and joins."""
    if isinstance(want, dict):
        return isinstance(actual, dict) and all(assert_subset(v, actual.get(k)) for k, v in want.items())
    if isinstance(want, list):
        return isinstance(actual, list) and len(want) == len(actual) and all(assert_subset(v, other) for v, other in zip(want, actual))
    if isinstance(want, str) and want.lower().startswith("/subscriptions/"):
        return isinstance(actual, str) and want.casefold() == actual.casefold()
    return want == actual


def ensure(graph, collection, body):
    matches = [item["id"] for item in graph.rows(collection + "?$select=id,displayName")
               if item["displayName"] == body["displayName"]]
    if len(matches) > 1:
        raise ValueError(f"Multiple {collection} match {body['displayName']!r}")
    if not matches:
        return graph.request("POST", collection, body)["id"]
    path = collection + "/" + quote(matches[0], safe="") + "?$select=" + ",".join(body)
    if not assert_subset(body, graph.request("GET", path)):
        raise ValueError(f"Existing {collection} named {body['displayName']!r} has a different configuration")
    return matches[0]


def wait_for(check, deadline, interval):
    while True:
        value = check()
        if value is not None:
            return value
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise TimeoutError("Windows 365 is still provisioning. Rerun to continue checking the same resources.")
        time.sleep(min(interval, remaining))


def validate_network(network):
    expected = {"subscriptionId", "resourceGroupId", "virtualNetworkId", "subnetId"}
    if set(network) != expected:
        raise ValueError("Use the network output object from Terraform or Bicep")
    subscription = str(UUID(network["subscriptionId"]))
    group = network["resourceGroupId"].casefold()
    vnet = network["virtualNetworkId"].casefold()
    subnet = network["subnetId"].casefold()
    if not (re.fullmatch(f"/subscriptions/{subscription}/resourcegroups/[^/]+", group) and
            re.fullmatch(re.escape(group) + r"/providers/microsoft\.network/virtualnetworks/[^/]+", vnet) and
            re.fullmatch(re.escape(vnet) + r"/subnets/[^/]+", subnet)):
        raise ValueError("The subscription, resource group, VNet and subnet IDs must describe the same network")


def configure(graph, network, name, image, group=None, *, timeout=3600, interval=30):
    validate_network(network)
    if group:
        group = str(UUID(group))
    image_object = graph.request("GET", "galleryImages/" + quote(image, safe=""))
    if image_object["id"] != image or image_object.get("status") not in ("supported", "supportedWithWarning"):
        raise ValueError("The selected gallery image is unavailable")
    anc = ensure(graph, ANC, {**network, "displayName": name, "connectionType": "azureADJoin"})
    anc_path = ANC + "/" + quote(anc, safe="")

    def health():
        result = graph.request("GET", anc_path + "?$select=id,healthCheckStatus,healthCheckStatusDetail")
        status = result["healthCheckStatus"]
        if status in ("passed", "informational"):
            return result
        if status in ("pending", "running"):
            return None
        raise RuntimeError(f"ANC health is {status}: {json.dumps(result.get('healthCheckStatusDetail'))}")

    health_result = wait_for(health, time.monotonic() + timeout, interval)
    policy = ensure(graph, POLICIES, {
        "displayName": name, "imageType": "gallery", "imageId": image, "enableSingleSignOn": True,
        "domainJoinConfigurations": [{"domainJoinType": "azureADJoin", "onPremisesConnectionId": anc}],
    })
    if group:
        path = POLICIES + "/" + quote(policy, safe="")
        existing = graph.request("GET", path + "?$expand=assignments")["assignments"]
        targets = [a["target"].get("groupId", "").lower() for a in existing]
        if group not in targets:
            if existing:
                raise ValueError("This policy already targets a different group. Review assignments before changing them.")
            graph.request("POST", path + "/assign", {"assignments": [{"target": {
                "@odata.type": "microsoft.graph.cloudPcManagementGroupAssignmentTarget", "groupId": group}}]})
    return {"connectionId": anc, "healthCheckStatus": health_result["healthCheckStatus"], "provisioningPolicyId": policy,
            "requestedGroupId": group}


def verify_pc(graph, policy, user, *, timeout=3600, interval=30):
    def read():
        selected = [row for row in graph.rows("cloudPCs?$select=id,displayName,provisioningPolicyId,userPrincipalName,status,statusDetail")
                    if row.get("provisioningPolicyId") == policy and (row.get("userPrincipalName") or "").casefold() == user.casefold()]
        if not selected:
            return None
        if len(selected) != 1:
            raise ValueError("Multiple Cloud PCs match; examine their individual Intune records")
        pc = selected[0]
        if pc["status"] in ("provisioned", "provisionedWithWarnings"):
            return pc
        if pc["status"] in ("notProvisioned", "provisioning", "pendingProvision", "preparing"):
            return None
        raise RuntimeError(f"Cloud PC is {pc['status']}: {json.dumps(pc.get('statusDetail'))}")
    return wait_for(read, time.monotonic() + timeout, interval)


@contextmanager
def deployment_lock(name):
    key = hashlib.sha256(name.casefold().encode()).hexdigest()
    path = Path(tempfile.gettempdir()) / f"w365-{key}.sqlite"
    with closing(sqlite3.connect(path, timeout=1)) as connection:
        try:
            connection.execute("BEGIN IMMEDIATE")
        except sqlite3.OperationalError as exc:
            raise RuntimeError("Another local deployment is using this policy name") from exc
        yield


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--network", required=True, type=Path)
    parser.add_argument("--name", required=True, help="Unique ANC and provisioning policy display name")
    parser.add_argument("--image-id", required=True, help="An image ID from this tenant's Graph galleryImages collection")
    parser.add_argument("--assign-group", help="Assign to this licensed pilot group and initiate provisioning")
    parser.add_argument("--verify-user", help="Wait for one licensed user's Cloud PC under the policy")
    parser.add_argument("--timeout", type=int, default=3600)
    args = parser.parse_args()
    token = os.environ.get("GRAPH_ACCESS_TOKEN")
    if not token:
        parser.error("Set GRAPH_ACCESS_TOKEN for Microsoft Graph")
    if args.timeout < 0 or not args.name.strip() or not args.image_id.strip():
        parser.error("Supply a name, image ID and nonnegative timeout")
    graph = Graph(token)
    with deployment_lock(args.name):
        result = configure(graph, json.loads(args.network.read_text(encoding="utf-8-sig")), args.name, args.image_id,
                           args.assign_group, timeout=args.timeout)
    print(json.dumps(result, indent=2), flush=True)
    if args.verify_user:
        print(json.dumps(verify_pc(Graph(token, beta=True), result["provisioningPolicyId"], args.verify_user, timeout=args.timeout), indent=2))


if __name__ == "__main__":
    main()
