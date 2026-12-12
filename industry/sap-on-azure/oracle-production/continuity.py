"""Read an SAP Gateway pilot entity and verify its primary Oracle service through a planned role transition."""

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import time
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit
from urllib.request import build_opener, HTTPRedirectHandler, Request

import oracledb


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def business_entity(url, token, key, value, fields):
    endpoint = urlsplit(url)
    fixture = (
        endpoint.scheme == "http" and endpoint.hostname == "127.0.0.1" and token is None
    )
    if (
        (not fixture and endpoint.scheme != "https")
        or not endpoint.hostname
        or endpoint.username
        or endpoint.password
        or endpoint.query
        or endpoint.fragment
    ):
        raise ValueError(
            "Supply an HTTPS SAP Gateway single-entity URL without credentials or query parameters."
        )
    if (
        not fields
        or len(set(fields)) != len(fields)
        or not all(
            re.fullmatch(r"[a-zA-Z_][a-zA-Z_0-9]*", field) for field in [key, *fields]
        )
    ):
        raise ValueError("Select distinct stable business fields and one key field.")
    headers = {"Accept": "application/json", "Cache-Control": "no-cache"}
    if token:
        headers["Authorization"] = "Bearer " + token
    with build_opener(NoRedirect()).open(
        Request(url, headers=headers), timeout=10
    ) as response:
        data = json.load(response)["d"]
    if str(data[key]) != value:
        raise ValueError("SAP Gateway did not return the requested pilot object.")
    selected = {field: data[field] for field in fields}
    if any(isinstance(v, (dict, list)) or v is None for v in selected.values()):
        raise ValueError("Choose populated scalar business fields.")
    digest = hashlib.sha256(
        json.dumps(
            selected, sort_keys=True, separators=(",", ":"), ensure_ascii=False
        ).encode()
    ).hexdigest()
    return {"key": key, "value": value, "fields": sorted(selected), "sha256": digest}


def primary_state(connection, members):
    with connection.cursor() as cur:
        dbid, name, role, mode, protection = cur.execute(
            "select dbid,db_unique_name,database_role,open_mode,protection_mode from v$database"
        ).fetchone()
        names = {m.upper() for m in members}
        if (
            len(names) != 2
            or name.upper() not in names
            or role != "PRIMARY"
            or mode != "READ WRITE"
            or protection not in {"MAXIMUM AVAILABILITY", "MAXIMUM PROTECTION"}
        ):
            raise ValueError(
                "Require the expected read/write Data Guard primary with synchronous protection."
            )
        (peer,) = names - {name.upper()}
        rows = cur.execute(
            """select synchronization_status, gap_status from v$archive_dest_status
              where upper(db_unique_name)=:peer and type='PHYSICAL' and status='VALID'""",
            peer=peer,
        ).fetchall()
        if ("OK", "NO GAP") not in rows:
            raise ValueError(
                "The expected physical standby must report synchronized redo and no gap."
            )
    return {
        "dbid": int(dbid),
        "primary": name.upper(),
        "standby": peer,
        "protection": protection,
    }


def observe(args):
    observed = business_entity(
        args.url, os.environ["SAP_PILOT_BEARER"], args.key, args.value, args.field
    )
    with oracledb.connect(
        user=os.environ["ORACLE_PROOF_USER"],
        password=os.environ["ORACLE_PROOF_PASSWORD"],
        dsn=os.environ["ORACLE_PROOF_DSN"],
    ) as connection:
        database = primary_state(connection, args.members)
    return {
        "sid": args.sid,
        "url": args.url,
        "entity": observed,
        "database": database,
        "observed_utc": datetime.now(timezone.utc).isoformat(),
    }


def compare(before, after):
    for name in ("sid", "url", "entity"):
        if before[name] != after[name]:
            raise ValueError(f"Pilot evidence changed for {name}.")
    a, b = before["database"], after["database"]
    if (
        a["dbid"] != b["dbid"]
        or a["primary"] != b["standby"]
        or a["standby"] != b["primary"]
        or a["primary"] == a["standby"]
    ):
        raise ValueError(
            "The same Oracle database must report reversed primary and physical standby roles."
        )
    if datetime.fromisoformat(after["observed_utc"]) <= datetime.fromisoformat(
        before["observed_utc"]
    ):
        raise ValueError("The verification must follow capture.")


def monitor(before, args):
    start = time.monotonic()
    deadline = start + args.timeout
    failed = 0
    while time.monotonic() < deadline:
        try:
            current = observe(args)
        except (
            HTTPError,
            URLError,
            TimeoutError,
            oracledb.Error,
            ValueError,
            KeyError,
        ):
            # The two probes can fail while services reconnect. Do not persist credentials or error bodies.
            failed += 1
        else:
            if current["database"]["primary"] != before["database"]["primary"]:
                compare(before, current)
                return {
                    "after": current,
                    "seconds_to_confirm": round(time.monotonic() - start, 3),
                    "unhealthy_samples": failed,
                }
        time.sleep(min(args.interval, max(0, deadline - time.monotonic())))
    raise TimeoutError(
        "Timed out waiting for SAP and the reversed synchronized Oracle pair."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["capture", "monitor"])
    parser.add_argument("--sid", required=True)
    parser.add_argument("--url", required=True)
    parser.add_argument("--key", required=True)
    parser.add_argument("--value", required=True)
    parser.add_argument("--field", action="append", required=True)
    parser.add_argument("--members", nargs=2, required=True)
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--timeout", type=int, default=600)
    parser.add_argument("--interval", type=int, default=5)
    args = parser.parse_args()
    if (
        not re.fullmatch("[A-Z][A-Z0-9]{2}", args.sid)
        or min(args.timeout, args.interval) <= 0
    ):
        parser.error("Use an SAP SID and positive observation intervals.")
    if args.output.exists():
        parser.error("Use a new receipt path.")
    if args.action == "capture":
        result = observe(args)
    elif args.baseline:
        result = monitor(json.loads(args.baseline.read_text(encoding="utf-8")), args)
    else:
        parser.error("Monitor needs the earlier --baseline receipt.")
    with args.output.open("x", encoding="utf-8") as file:
        json.dump(result, file, indent=2)
        file.write("\n")
