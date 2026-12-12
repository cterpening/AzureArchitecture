"""Correlate host-observed SQL metadata with Arc inventory, agent instance view and Azure Policy."""
import argparse
from datetime import datetime, timedelta, timezone
import json
import os
from pathlib import Path
import re
import time
from urllib.parse import urlencode

import requests


BASE = "https://management.azure.com"
MACHINE = "2025-01-13"
DATA = "2026-01-01"
POLICY = "2024-10-01"
EXT = "WindowsAgent.SqlServer"


class Arm:
    def __init__(self, token):
        self.session = requests.Session()
        self.session.headers["Authorization"] = "Bearer " + token

    def call(self, method, url, *, pending=False):
        if not url.startswith(BASE + "/subscriptions/"):
            raise ValueError("Unexpected ARM page URL")
        response = self.session.request(method, url, timeout=30, allow_redirects=False)
        if pending and response.status_code == 404:
            return None
        if response.status_code != 200:
            raise RuntimeError(f"{method} returned HTTP {response.status_code}. {response.text[:400]}")
        return response.json()

    def rows(self, method, url):
        while url:
            page = self.call(method, url)
            yield from page["value"]
            url = page.get("nextLink") or page.get("@odata.nextLink")


def fresh(iso, now, max_age, since=None):
    if not iso:
        return False
    observation = datetime.fromisoformat(iso.replace("Z", "+00:00"))
    return (observation.tzinfo is not None and now - max_age <= observation <= now + timedelta(minutes=5)
            and (since is None or observation >= since))


def edition(value):
    for family in ["developer", "express", "evaluation", "enterprise", "standard", "web"]:
        if family in value.casefold():
            return family
    return value.casefold()


def inspect(arm, machine, witness, expected_policy, max_age, since=None):
    now = datetime.now(timezone.utc)
    rg = machine[:machine.lower().index("/providers/")]
    extension = arm.call("GET", BASE + machine + "/extensions/" + EXT + "?api-version=" + MACHINE, pending=True)
    if not extension:
        return None, "No SQL extension yet"
    props = extension["properties"]
    instance = props.get("instanceView") or {}
    runtime = instance.get("status") or {}
    if (props.get("publisher") != "Microsoft.AzureData" or props.get("type") != EXT or
            props.get("provisioningState") != "Succeeded" or not instance.get("typeHandlerVersion") or
            (runtime.get("code") or "").casefold() not in ("success", "succeeded", "provisioningstate/succeeded")):
        return None, f"SQL extension health: {props.get('provisioningState')}, {runtime.get('code')}"
    if (props.get("settings") or {}).get("SqlManagement", {}).get("IsEnabled") is False:
        return None, "SQL management is disabled in the extension settings"
    host = arm.call("GET", BASE + machine + "?api-version=" + MACHINE, pending=True)
    if not host or host["properties"].get("status") != "Connected":
        return None, "Arc machine is not Connected"
    if (host["properties"].get("osType") or "").lower() != "windows":
        raise ValueError("Expected a Windows Arc machine")
    reported_names = [host["properties"].get(k) for k in ["machineFqdn", "dnsFqdn", "displayName"]]
    if witness["machineName"].casefold() not in [name.split(".")[0].casefold() for name in reported_names if name]:
        return None, "SQL source host name differs from Arc machine metadata"
    inventory = arm.rows("GET", BASE + rg + "/providers/Microsoft.AzureArcData/sqlServerInstances?api-version=" + DATA)
    matches = [row for row in inventory if (row["properties"].get("containerResourceId") or "").casefold() == machine.casefold()
               and (row["properties"].get("instanceName") or "").casefold() == witness["instanceName"].casefold()]
    if len(matches) != 1:
        return None, f"Expected one host-bound Arc SQL instance; found {len(matches)}"
    row = matches[0]["properties"]
    if row.get("status") not in ("Registered", "Connected") or row.get("provisioningState") != "Succeeded":
        return None, "SQL instance registration is incomplete"
    if (witness["productVersion"] not in [row.get("currentVersion"), row.get("patchLevel")]
            or edition(row.get("edition") or "") != edition(witness["edition"])):
        return None, "Arc SQL version or edition differs from the SQL Server observation"
    if not fresh(row.get("lastInventoryUploadTime"), now, max_age, since):
        return None, "Arc SQL inventory is stale"
    assignment = machine + "/providers/Microsoft.Authorization/policyAssignments/arc-sql-health"
    query = urlencode({"api-version": POLICY, "$filter": f"PolicyAssignmentId eq '{assignment}' and ResourceId eq '{machine}'"})
    states = arm.rows("POST", BASE + rg + "/providers/Microsoft.PolicyInsights/policyStates/latest/queryResults?" + query)
    states = [s for s in states if (s.get("policyAssignmentId") or "").casefold() == assignment.casefold()
              and (s.get("resourceId") or "").casefold() == machine.casefold() and fresh(s.get("timestamp"), now, max_age, since)]
    if not states:
        return None, "No recent policy evaluation for this host and assignment"
    latest = max(states, key=lambda s: datetime.fromisoformat(s["timestamp"].replace("Z", "+00:00")))
    if latest.get("complianceState") != expected_policy:
        return None, f"Policy returned {latest.get('complianceState')}, expected {expected_policy}"
    return {"machine": machine, "extensionVersion": instance["typeHandlerVersion"], "extensionStatus": runtime["code"],
            "instance": matches[0]["id"], "instanceName": row["instanceName"], "version": witness["productVersion"],
            "edition": row["edition"], "inventoryUtc": row["lastInventoryUploadTime"], "policyAssignmentId": assignment,
            "policyState": latest["complianceState"], "policyUtc": latest["timestamp"]}, None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--machine-id", required=True)
    parser.add_argument("--witness", type=Path, required=True)
    parser.add_argument("--timeout", type=int, default=0, help="Seconds to wait for inventory and policy reporting")
    parser.add_argument("--max-age-hours", type=int, default=36)
    parser.add_argument("--after", help="Require both Azure observations on or after this timezone-qualified ISO 8601 time")
    args = parser.parse_args()
    if not re.fullmatch(r"/subscriptions/[0-9a-f-]{36}/resourceGroups/[\w.()-]+/providers/Microsoft\.HybridCompute/machines/[\w.-]+", args.machine_id, re.I):
        parser.error("Supply the full connected machine resource ID")
    if args.max_age_hours < 1 or args.timeout < 0:
        parser.error("Supply positive freshness and nonnegative timeout")
    since = datetime.fromisoformat(args.after.replace("Z", "+00:00")) if args.after else None
    if since and since.tzinfo is None:
        parser.error("--after must include its time zone")
    age = timedelta(hours=args.max_age_hours)
    witness = json.loads(args.witness.read_text(encoding="utf-8-sig"))
    if not fresh(witness["observedUtc"], datetime.now(timezone.utc), age):
        parser.error("Refresh the SQL Server witness")
    token = os.environ.get("ARM_ACCESS_TOKEN")
    if not token:
        parser.error("Supply an ARM_ACCESS_TOKEN for the verification identity")
    arm = Arm(token)
    deadline = time.monotonic() + args.timeout
    while True:
        result, reason = inspect(arm, args.machine_id, witness, "Compliant", age, since)
        if result:
            print(json.dumps(result, indent=2))
            return
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise SystemExit(reason)
        print(reason, flush=True)
        time.sleep(min(30, remaining))


if __name__ == "__main__":
    main()
