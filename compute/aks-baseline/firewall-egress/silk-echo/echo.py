"""Create a new Silk Echo clone and produce a provenance receipt for a clone-only SQL service."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import sqlite3
import time
from urllib.parse import quote, urlsplit

import requests


def check(condition, message):
    if not condition:
        raise ValueError(message)


class Flex:
    def __init__(self, url, token):
        parsed = urlsplit(url)
        check(parsed.scheme == "https" and parsed.hostname and parsed.path in ("", "/") and
              not (parsed.username or parsed.password or parsed.query or parsed.fragment), "Use the trusted HTTPS origin for Flex.")
        self.url = url.rstrip("/")
        self.session = requests.Session()
        self.session.headers["Authorization"] = "Bearer " + token

    def request(self, method, path, body=None, ref=None):
        response = self.session.request(method, self.url + path, json=body,
                                        headers={"hs-ref-id": ref} if ref else {}, allow_redirects=False, timeout=45)
        if not 200 <= response.status_code < 300:
            raise RuntimeError(f"Flex {method} {path} returned HTTP {response.status_code}.")
        return response.json()


def check_spec(s):
    for field in ("sourceHost", "cloneHost", "sourceSqlServer", "cloneSqlServer", "sourceDb", "cloneDb"):
        check(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,62}", s[field]), "Invalid identifier " + field)
    check(str(s["sourceDbId"]).isdigit() and s["cloneDb"].startswith("pilot_"), "Choose an unused pilot_ database and a source DB ID.")
    for old, new in (("sourceHost", "cloneHost"), ("sourceSqlServer", "cloneSqlServer"), ("sourceDb", "cloneDb")):
        check(s[old].casefold() != s[new].casefold(), "Source and clone must have distinct identities.")


def task_receipt(flex, spec, task):
    result = task["result"]
    check(task["command_type"] == "CreateCloneCommand" and not task.get("error"), "Unexpected Flex task result.")
    clones = result["cloned_dbs"]
    check(len(clones) == 1, "Unexpected clone count.")
    clone = clones[0]
    check(clone["host_id"] == spec["cloneHost"] and clone["source_host_id"] == spec["sourceHost"] and
          clone["name"] == spec["cloneDb"] and clone["source_db_name"] == spec["sourceDb"] and
          str(clone["source_db_id"]) == str(spec["sourceDbId"]), "Flex clone lineage does not match.")
    snap_id = result["db_snapshot"]["id"]
    rows = [s for s in flex.request("GET", "/api/echo/v1/db_snapshots") if s["id"] == snap_id]
    check(len(rows) == 1, "Missing or ambiguous snapshot.")
    snap = rows[0]
    check(snap["host_id"] == spec["sourceHost"] and snap["consistency_level"] == "application" and
          any(str(d["db_id"]) == str(spec["sourceDbId"]) and d["db_name"] == spec["sourceDb"] and not d["is_echo_db"]
              for d in snap["databases"]), "Snapshot does not match the application-consistent source.")
    return {**{k: spec[k] for k in ("sourceHost", "cloneHost", "sourceSqlServer", "cloneSqlServer", "sourceDb", "cloneDb")},
            "snapshotId": snap_id, "snapshotUnix": int(snap["timestamp"]), "taskId": task["request_id"]}


def provision(flex, spec, journal, wait=600):
    check_spec(spec)
    fingerprint = hashlib.sha256(json.dumps([flex.url, spec], sort_keys=True).encode()).hexdigest()
    db = sqlite3.connect(journal, timeout=45)
    try:
        db.execute("CREATE TABLE IF NOT EXISTS run (id INTEGER PRIMARY KEY CHECK(id=1), fingerprint TEXT, ref TEXT, task TEXT)")
        db.execute("BEGIN IMMEDIATE")
        state = db.execute("SELECT fingerprint,ref,task FROM run").fetchone()
        endpoint = "/api/echo/v1/echo_dbs"
        if state:
            check(state[0] == fingerprint, "The journal has a different Flex topology.")
            _, ref, task_id = state
            db.commit()
            if not task_id:
                matches = [t for t in flex.request("GET", "/api/echo/v1/tasks") if t.get("ref_id") == ref and t["command_type"] == "CreateCloneCommand"]
                check(len(matches) == 1, "Ambiguous submission. Inspect the Flex task list using reference " + ref)
                task_id = matches[0]["request_id"]
        else:
            src = flex.request("GET", "/api/v1/hosts/" + quote(spec["sourceHost"]) + "/databases")
            dst = flex.request("GET", "/api/v1/hosts/" + quote(spec["cloneHost"]) + "/databases")
            check(any(str(d["id"]) == str(spec["sourceDbId"]) and d["name"] == spec["sourceDb"] and d["host_id"] == spec["sourceHost"]
                      and d["vendor"].lower() == "mssql" and d["status"].upper() == "ONLINE" for d in src), "Source inventory mismatch.")
            check(all(d["name"].casefold() != spec["cloneDb"].casefold() for d in dst), "Use a new clone name.")
            ref = secrets.token_hex(4)
            body = {"source_host_id": spec["sourceHost"], "destinations": [{"host_id": spec["cloneHost"],
                    "db_id": str(spec["sourceDbId"]), "db_name": spec["cloneDb"]}], "name_prefix": "pilot_" + ref,
                    "consistency_level": "application", "target_state": "online"}
            approval = flex.request("POST", endpoint + "/__validate", body, ref)
            check(approval.get("valid") is True and not approval.get("issues"), "Flex rejected clone preflight.")
            db.execute("INSERT INTO run VALUES (1,?,?,NULL)", (fingerprint, ref))
            db.commit()
            task_id = flex.request("POST", endpoint, body, ref)["request_id"]
        db.execute("UPDATE run SET task=? WHERE id=1", (task_id,))
        db.commit()
        deadline = time.monotonic() + wait
        while time.monotonic() < deadline:
            task = flex.request("GET", "/api/echo/v1/tasks/" + quote(task_id, safe=""))
            check(task["request_id"] == task_id and task["ref_id"] == ref, "Flex task identity mismatch.")
            if task["state"] == "completed":
                return task_receipt(flex, spec, task)
            check(task["state"] == "running", "Flex clone task failed or was aborted.")
            time.sleep(2)
        raise TimeoutError("Resume the same journal to continue observing the task.")
    finally:
        db.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("spec", type=Path)
    parser.add_argument("--journal", type=Path, required=True)
    parser.add_argument("--wait", type=int, default=600)
    args = parser.parse_args()
    api = Flex(os.environ["SILK_FLEX_URL"], os.environ["SILK_FLEX_TOKEN"])
    print(json.dumps(provision(api, json.loads(args.spec.read_text(encoding="utf-8-sig")), args.journal, args.wait), indent=2))
