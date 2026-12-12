"""Match one Defender XDR incident to its actual members in the Sentinel workspace."""

import argparse
from collections import Counter
from datetime import datetime, timedelta
import json
from pathlib import Path
import re
from uuid import UUID

ROOT = Path(__file__).resolve().parent
PRODUCTS = json.loads((ROOT / "products.json").read_text(encoding="utf-8"))


def utc(value):
    stamp = datetime.fromisoformat(value.replace("Z", "+00:00"))
    if stamp.tzinfo is None:
        raise ValueError("Alert timestamps must carry their UTC offset.")
    return stamp


def reconcile(
    incident, rows, tenant, workspace, products=(), tolerance=timedelta(minutes=2)
):
    tenant, workspace = str(UUID(tenant)), str(UUID(workspace))
    case = str(incident["id"])
    if not re.fullmatch(r"[0-9]+", case) or str(UUID(incident["tenantId"])) != tenant:
        raise ValueError("Unexpected incident or tenant.")
    alerts = incident["alerts"]
    if not alerts or not rows:
        raise ValueError(
            "Both the source alerts and the Sentinel membership are required."
        )
    names = {str(UUID(row["IncidentName"])) for row in rows}
    if len(names) != 1:
        raise ValueError(
            "More than one Sentinel incident claims the provider incident."
        )
    aliases = {}
    for alert in alerts:
        if str(alert["incidentId"]) != case or str(UUID(alert["tenantId"])) != tenant:
            raise ValueError("A source alert belongs to another incident or tenant.")
        for key in {alert["id"], alert.get("providerAlertId")} - {None, ""}:
            if key in aliases and aliases[key]["id"] != alert["id"]:
                raise ValueError("Two source alerts share the same identifier.")
            aliases[key] = alert
    seen = set()
    seen_members = set()
    matched = []
    for row in rows:
        if (
            str(row["ProviderIncidentId"]) != case
            or str(UUID(row["Workspace"])) != workspace
        ):
            raise ValueError(
                "A Sentinel row is outside the selected case or workspace."
            )
        member = row["AlertId"]
        if not member or member in seen_members:
            raise ValueError("Duplicate or empty Sentinel alert membership.")
        hit = {
            aliases[x]["id"]: aliases[x]
            for x in (member, row.get("VendorOriginalId"))
            if x in aliases
        }
        if len(hit) != 1:
            raise ValueError("A Sentinel member has no unique source alert.")
        alert = next(iter(hit.values()))
        if alert["id"] in seen:
            raise ValueError("A source alert matched multiple Sentinel members.")
        source = alert["serviceSource"]
        if str(row.get("ProductName")).casefold() not in {
            p.casefold() for p in PRODUCTS.get(source, [])
        }:
            raise ValueError(
                "The product recorded by Sentinel differs from the source."
            )
        start, end = utc(alert["firstActivityDateTime"]), utc(
            alert["lastActivityDateTime"]
        )
        actual_start, actual_end = utc(row["StartTime"]), utc(row["EndTime"])
        if (
            end < start
            or actual_end < actual_start
            or abs(actual_start - start) > tolerance
            or abs(actual_end - end) > tolerance
        ):
            raise ValueError("Alert activity windows differ across the two services.")
        matched.append(
            {
                "sourceAlertId": alert["id"],
                "sentinelAlertId": member,
                "product": source,
                "firstActivity": start.isoformat(),
                "lastActivity": end.isoformat(),
            }
        )
        seen.add(alert["id"])
        seen_members.add(member)
    if len(alerts) != len(seen) or seen != {a["id"] for a in alerts}:
        raise ValueError("The two services report different incident membership.")
    counts = Counter(a["product"] for a in matched)
    missing = set(products) - set(counts)
    if missing:
        raise ValueError(
            "Required product signal missing: " + ", ".join(sorted(missing))
        )
    return {
        "graphIncident": case,
        "sentinelIncident": names.pop(),
        "tenant": tenant,
        "workspace": workspace,
        "products": dict(sorted(counts.items())),
        "members": sorted(matched, key=lambda a: a["sourceAlertId"]),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--incident", type=Path, required=True)
    parser.add_argument("--rows", type=Path, required=True)
    parser.add_argument("--tenant", required=True)
    parser.add_argument("--workspace", required=True)
    parser.add_argument("--product", action="append", default=[], choices=PRODUCTS)
    args = parser.parse_args()
    print(
        json.dumps(
            reconcile(
                json.loads(args.incident.read_text(encoding="utf-8-sig")),
                json.loads(args.rows.read_text(encoding="utf-8-sig")),
                args.tenant,
                args.workspace,
                args.product,
            ),
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
