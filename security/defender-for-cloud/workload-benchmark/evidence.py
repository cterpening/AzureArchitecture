"""Join Azure Policy results to the expected resource/control pairs for one workload."""

import argparse
from collections import Counter, defaultdict
from datetime import datetime, timedelta, timezone
import json
from pathlib import Path
import re
import sys

CONTROLS = json.loads(
    Path(__file__).with_name("controls.json").read_text(encoding="utf-8")
)
GROUP = re.compile(
    r"/subscriptions/[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/resourcegroups/[^/]+",
    re.I,
)


def instant(value):
    parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    if parsed.tzinfo is None:
        raise ValueError("A timestamp must carry a UTC offset.")
    return parsed.astimezone(timezone.utc)


def assess(group, resources, states, now, max_age):
    group = group.lower().rstrip("/")
    if not GROUP.fullmatch(group) or max_age <= timedelta(0):
        raise ValueError("Supply one resource group ID and a positive evidence age.")
    types = {t.lower() for c in CONTROLS for t in c["resourceTypes"]}
    by_id = {}
    for resource in resources:
        rid, kind = resource["id"].lower(), resource["type"].lower()
        if kind not in types:
            continue
        prefix = group + "/providers/" + kind + "/"
        if (
            not rid.startswith(prefix)
            or not rid[len(prefix) :]
            or "/" in rid[len(prefix) :]
        ):
            raise ValueError(
                "Inventory contains a resource outside the selected workload."
            )
        if rid in by_id:
            raise ValueError("Inventory contains a duplicate resource.")
        by_id[rid] = kind
    if set(by_id.values()) != types:
        raise ValueError(
            "The pilot inventory needs a supported Linux VM and a storage account."
        )

    assignments = {
        group
        + "/providers/microsoft.authorization/policyassignments/baseline-"
        + c["key"]: c
        for c in CONTROLS
    }
    observed = defaultdict(list)
    for row in states:
        control = assignments.get(row["policyAssignmentId"].lower())
        rid = row["resourceId"].lower()
        if control is None or rid not in by_id:
            continue
        definition = (
            "/providers/microsoft.authorization/policydefinitions/"
            + control["definitionId"]
        )
        status = row["complianceState"]
        observed_version = row.get("policyDefinitionVersion")
        if not observed_version:
            status = "VersionMissing"
        elif row["policyDefinitionId"].lower() != definition or not re.fullmatch(
            re.escape(control["version"][:-1]) + r"[0-9]+", observed_version
        ):
            status = "DefinitionMismatch"
        timestamp = instant(row["timestamp"])
        if timestamp > now + timedelta(minutes=5):
            status = "FutureTimestamp"
        observed[rid, control["key"]].append((timestamp, status))

    report = []
    for rid, kind in sorted(by_id.items()):
        for control in CONTROLS:
            if kind not in [t.lower() for t in control["resourceTypes"]]:
                continue
            events = observed[rid, control["key"]]
            at = None
            state = "Missing"
            if events:
                at = max(t for t, _ in events)
                values = {s for t, s in events if t == at}
                if now - at > max_age:
                    state = "Stale"
                elif len(values) != 1:
                    state = "Conflicting"
                else:
                    state = values.pop()
            report.append(
                {
                    "resourceId": rid,
                    "control": control["benchmark"],
                    "check": control["key"],
                    "state": state,
                    "observedAt": at.isoformat() if at else None,
                }
            )
    counts = Counter(r["state"] for r in report)
    return {
        "resourceGroup": group,
        "assessedAt": now.isoformat(),
        "counts": dict(sorted(counts.items())),
        "passed": counts["Compliant"] == len(report),
        "checks": report,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--group", required=True)
    parser.add_argument("--inventory", required=True, type=Path)
    parser.add_argument("--states", required=True, type=Path)
    parser.add_argument("--max-age-hours", type=int, default=48)
    args = parser.parse_args()
    read = lambda p: json.loads(p.read_text(encoding="utf-8-sig"))
    result = assess(
        args.group,
        read(args.inventory),
        read(args.states),
        datetime.now(timezone.utc),
        timedelta(hours=args.max_age_hours),
    )
    print(json.dumps(result, indent=2))
    return 0 if result["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
