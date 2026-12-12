"""Read one permitted case from Graph and Log Analytics, then reconcile its membership."""

import argparse
import json
from pathlib import Path
import re
from urllib.parse import urlencode, urlsplit
from urllib.request import Request
from uuid import UUID

from reconcile import PRODUCTS, reconcile

GRAPH = "https://graph.microsoft.com"
LOGS = "https://api.loganalytics.azure.com"


def request(url, token, body=None):
    # Do not forward an Authorization header on a redirect.
    from urllib.request import HTTPRedirectHandler, build_opener

    class SameEndpoint(HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl):
            raise ValueError("Unexpected API redirect.")

    data = json.dumps(body).encode() if body is not None else None
    req = Request(
        url,
        data=data,
        headers={
            "Authorization": "Bearer " + token,
            "Content-Type": "application/json",
        },
    )
    with build_opener(SameEndpoint()).open(req, timeout=30) as response:
        return json.load(response)


def collect(incident_id, tenant, workspace, credential, products, fetch=request):
    if not re.fullmatch(r"[0-9]+", incident_id):
        raise ValueError("Supply the numeric provider incident ID.")
    tenant, workspace = str(UUID(tenant)), str(UUID(workspace))
    graph_token = credential.get_token(GRAPH + "/SecurityIncident.Read.All").token
    endpoint = GRAPH + "/v1.0/security/incidents/" + incident_id
    incident = fetch(endpoint + "?" + urlencode({"$expand": "alerts"}), graph_token)
    if str(incident["id"]) != incident_id or str(UUID(incident["tenantId"])) != tenant:
        raise ValueError("Graph returned an unexpected incident.")
    next_link = incident.get("alerts@odata.nextLink")
    visited = set()
    while next_link:
        u = urlsplit(next_link)
        if (
            u.scheme != "https"
            or u.netloc != "graph.microsoft.com"
            or u.path != urlsplit(endpoint).path + "/alerts"
            or next_link in visited
        ):
            raise ValueError("Unexpected alert pagination endpoint.")
        visited.add(next_link)
        page = fetch(next_link, graph_token)
        incident["alerts"].extend(page["value"])
        next_link = page.get("@odata.nextLink")
    query = (
        (Path(__file__).with_name("membership.kql"))
        .read_text()
        .replace("__INCIDENT__", incident_id)
    )
    logs_token = credential.get_token("https://api.loganalytics.io/Data.Read").token
    response = fetch(
        LOGS + "/v1/workspaces/" + workspace + "/query", logs_token, {"query": query}
    )
    if "error" in response:
        raise ValueError("Log Analytics returned a partial or failed query.")
    (table,) = [t for t in response["tables"] if t["name"] == "PrimaryResult"]
    columns = [c["name"] for c in table["columns"]]
    if len(set(columns)) != len(columns):
        raise ValueError("Log Analytics returned duplicate column names.")
    rows = [dict(zip(columns, r, strict=True)) for r in table["rows"]]
    return reconcile(incident, rows, tenant, workspace, products)


def main():
    from azure.identity import DeviceCodeCredential

    p = argparse.ArgumentParser(description=__doc__)
    for arg in ("tenant", "workspace", "client", "incident"):
        p.add_argument("--" + arg, required=True)
    p.add_argument("--product", action="append", default=[], choices=PRODUCTS)
    a = p.parse_args()
    with DeviceCodeCredential(
        client_id=str(UUID(a.client)), tenant_id=str(UUID(a.tenant))
    ) as identity:
        print(
            json.dumps(
                collect(a.incident, a.tenant, a.workspace, identity, a.product),
                indent=2,
            )
        )


if __name__ == "__main__":
    main()
