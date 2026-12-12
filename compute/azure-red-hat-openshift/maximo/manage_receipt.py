"""Create a designated Manage test asset, then check its immutable identity after an independent restore."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
from urllib.error import HTTPError
from urllib.parse import urlencode, urlsplit
from urllib.request import build_opener, HTTPRedirectHandler, Request


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


class Manage:
    def __init__(self, origin, key, opener=None):
        u = urlsplit(origin)
        if u.scheme != "https" or not u.hostname or u.username or u.password or u.path not in ("", "/") or u.query or u.fragment:
            raise ValueError("Supply the HTTPS origin of this Maximo Manage instance.")
        self.origin = origin.rstrip("/")
        self.key = key
        self.open = (opener or build_opener(NoRedirect())).open

    def request(self, method, site, number, body=None):
        if not all(re.fullmatch("[A-Za-z0-9_-]{1,16}", s) for s in (site, number)):
            raise ValueError("Use the exact alphanumeric test site and asset number.")
        path = "/maximo/api/os/mxapiasset"
        query = {"lean": "1"}
        if method == "GET":
            query.update({"oslc.where": f'siteid="{site}" and assetnum="{number}"', "oslc.select": "siteid,assetnum,assetuid,description,status",
                          "oslc.pageSize": "2"})
        request = Request(self.origin + path + "?" + urlencode(query), method=method, headers={"apikey": self.key, "Accept": "application/json",
                          "Content-Type": "application/json"}, data=json.dumps(body).encode() if body is not None else None)
        with self.open(request, timeout=20) as response:
            return json.load(response) if method == "GET" else None

    def find(self, site, number):
        response = self.request("GET", site, number)
        members = response["member"]
        if len(members) > 1:
            raise ValueError("The site and asset number must identify exactly one Manage asset.")
        if not members:
            return None
        row = {k: members[0][k] for k in ("assetnum", "siteid", "assetuid", "description", "status")}
        if row["siteid"] != site or row["assetnum"] != number or not row["status"] or int(row["assetuid"]) <= 0:
            raise ValueError("The returned row does not match the requested Manage asset.")
        return row


def checksum(row):
    return hashlib.sha256(json.dumps(row, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def capture(api, site, number, marker):
    description = "MAS recovery witness " + marker
    row = api.find(site, number)
    if row is None:
        try:
            api.request("POST", site, number, {"assetnum": number, "siteid": site, "description": description})
        except HTTPError as exc:
            if exc.code != 409:
                raise
        row = api.find(site, number)
    if not row or row["description"] != description:
        raise ValueError("The asset is missing or the number belongs to another witness. Existing assets are left untouched.")
    return {"source": api.origin, "capture_utc": datetime.now(timezone.utc).isoformat(), "asset": row, "sha256": checksum(row)}


def verify(api, evidence):
    if api.origin.lower() == evidence["source"].lower():
        raise ValueError("Use the independently restored Manage origin.")
    source = evidence["asset"]
    if evidence["sha256"] != checksum(source):
        raise ValueError("The captured witness is inconsistent.")
    row = api.find(source["siteid"], source["assetnum"])
    if row != source or checksum(row) != evidence["sha256"]:
        raise ValueError("The restored Manage asset UID, status or marker differs from the captured row.")
    return {"restored_origin": api.origin, "verified_utc": datetime.now(timezone.utc).isoformat(), "assetuid": row["assetuid"], "sha256": checksum(row)}


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--origin", required=True)
    sub = p.add_subparsers(dest="mode", required=True)
    create = sub.add_parser("capture")
    for name in ["site", "asset", "marker"]:
        create.add_argument("--" + name, required=True)
    create.add_argument("--output", type=Path, required=True)
    sub.add_parser("verify").add_argument("receipt", type=Path)
    a = p.parse_args()
    api = Manage(a.origin, os.environ["MAXIMO_API_KEY"])
    if a.mode == "capture":
        a.output.write_text(json.dumps(capture(api, a.site, a.asset, a.marker), indent=2) + "\n", encoding="utf-8")
    else:
        print(json.dumps(verify(api, json.loads(a.receipt.read_text(encoding="utf-8-sig"))), indent=2))
