"""Validate the approved catalog and emit one deployment's parameters."""
import argparse
from datetime import date
import json
from pathlib import Path
import re
import subprocess
import sys
from uuid import UUID

FIELDS = {"requestId", "status", "approvalRef", "mode", "alias", "displayName", "managementGroup",
          "location", "appGroupId", "costCenter", "budgetAmount", "budgetStart", "budgetEmail"}
SLUG = r"[a-z0-9][a-z0-9-]{0,39}"
IMMUTABLE = ("mode", "alias", "subscriptionId", "billingScope", "appGroupId", "location")


def unique_object(items):
    result = {}
    for key, value in items:
        if key in result:
            raise ValueError(f"Duplicate JSON field {key!r}")
        result[key] = value
    return result


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique_object)


def field(item, key, pattern, *, lower=False):
    value = item.get(key)
    if not isinstance(value, str):
        raise ValueError(f"Expected text for {key}")
    value = value.strip()
    if lower:
        value = value.lower()
    if not re.fullmatch(pattern, value):
        raise ValueError(f"Invalid {key}")
    return value


def guid(item, key):
    value = field(item, key, r"[0-9a-fA-F-]{36}")
    parsed = UUID(value)
    if not parsed.int or str(parsed) != value.lower():
        raise ValueError(f"Invalid {key}")
    return str(parsed)


def normalize(item, policy):
    if not isinstance(item, dict):
        raise ValueError("Expected one request object")
    mode = field(item, "mode", "create|adopt")
    scope_field = "billingScope" if mode == "create" else "subscriptionId"
    expected = FIELDS | {scope_field}
    if set(item) != expected:
        raise ValueError(f"Unexpected or missing fields: {sorted(set(item) ^ expected)}")
    if item["status"] != "approved":
        raise ValueError("Request has no approved status")

    request_id = field(item, "requestId", SLUG, lower=True)
    group = field(item, "managementGroup", r"[\w.()-]{1,90}")
    if group not in policy["managementGroups"]:
        raise ValueError("Management group is outside the platform policy")
    billing = ""
    sub = ""
    if mode == "create":
        billing = field(item, "billingScope", r"/providers/Microsoft\.Billing/billingAccounts/[^/\s]+/enrollmentAccounts/[^/\s]+")
        if billing not in policy["billingScopes"]:
            raise ValueError("Unapproved EA billing scope")
    else:
        sub = guid(item, "subscriptionId")
    start = date.fromisoformat(field(item, "budgetStart", r"[0-9]{4}-[0-9]{2}-[0-9]{2}"))
    if start.day != 1:
        raise ValueError("Budget must start on the first day of a month")
    amount = item["budgetAmount"]
    if type(amount) is not int or amount < 1 or amount > 2147483647:
        raise ValueError("Budget amount must be a positive integer within the ARM limit")
    return {
        "requestId": request_id, "mode": mode,
        "alias": field(item, "alias", SLUG, lower=True),
        "displayName": field(item, "displayName", r"[a-zA-Z0-9][a-zA-Z0-9 _-]{0,62}"),
        "managementGroup": group, "location": field(item, "location", r"[a-z][a-z0-9]{1,30}", lower=True),
        "subscriptionId": sub, "billingScope": billing, "appGroupId": guid(item, "appGroupId"),
        "tags": {"RequestId": request_id, "CostCenter": field(item, "costCenter", r"[\w .-]{1,64}"),
                 "ApprovalRef": field(item, "approvalRef", r"[a-zA-Z0-9][a-zA-Z0-9._-]{0,63}")},
        "budgetStart": f"{start.isoformat()}T00:00:00Z", "budgetAmount": amount,
        "budgetEmail": field(item, "budgetEmail", r"[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+"),
    }


def load_catalog(entries, policy):
    requests, aliases, subscriptions = {}, set(), set()
    for path, raw in entries:
        try:
            request = normalize(json.loads(raw, object_pairs_hook=unique_object), policy)
            key, alias, sub = request["requestId"], request["alias"], request["subscriptionId"]
            if key != path.stem or key in requests:
                raise ValueError("File name must match the unique request ID")
            if alias in aliases or (sub and sub in subscriptions):
                raise ValueError("Duplicate alias or existing subscription ID")
            requests[key] = request
            aliases.add(alias)
            subscriptions.add(sub)
        except ValueError as exc:
            raise ValueError(f"{path.name}: {exc}") from exc
    return requests


def current_entries(directory):
    if not directory.is_dir():
        raise ValueError(f"Missing request directory {directory}")
    return ((path, path.read_text(encoding="utf-8-sig")) for path in sorted(directory.glob("*.json")))


def previous_entries(directory, revision):
    if not re.fullmatch("[0-9a-f]{40}", revision):
        raise ValueError("Expected a full Git commit ID")
    git_root = Path(subprocess.check_output(["git", "-C", str(directory), "rev-parse", "--show-toplevel"],
                                            text=True).strip())
    relative = directory.resolve().relative_to(git_root).as_posix()
    files = subprocess.check_output(["git", "ls-tree", "-rz", "--name-only", revision, "--", relative], cwd=git_root)
    for name in files.decode().split("\0"):
        path = Path(name)
        if path.parent.as_posix() == relative and path.suffix == ".json":
            raw = subprocess.check_output(["git", "show", f"{revision}:{name}"], cwd=git_root)
            yield path, raw.decode("utf-8-sig")


def changes(catalog, baseline):
    for key, previous in baseline.items():
        if key not in catalog or any(catalog[key][k] != previous[k] for k in IMMUTABLE):
            raise ValueError(f"Existing subscription binding changed or was removed: {key}")
    return sorted(key for key in catalog if catalog[key] != baseline.get(key))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--catalog", required=True, type=Path)
    parser.add_argument("--policy", required=True, type=Path)
    parser.add_argument("--changed-since", help="Compare with this Git commit and output the changed request IDs")
    parser.add_argument("--request")
    parser.add_argument("--format", choices=["bicep", "terraform"])
    options = parser.parse_args()
    policy = read_json(options.policy)
    catalog = load_catalog(current_entries(options.catalog), policy)
    if options.changed_since:
        baseline = load_catalog(previous_entries(options.catalog, options.changed_since), policy)
        print(json.dumps(changes(catalog, baseline)))
        return
    if not options.format:
        raise ValueError("Select a parameter format or use --changed-since")
    if options.request not in catalog:
        raise ValueError("Requested ID is absent from the approved catalog")
    request = catalog[options.request]
    if options.format == "terraform":
        params = {"request": request}
    else:
        params = {"$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
                  "contentVersion": "1.0.0.0", "parameters": {"request": {"value": request}}}
    print(json.dumps(params, indent=2))


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
