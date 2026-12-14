"""Replay the local agent router or price sanitized Azure token counts offline."""

import argparse
import csv
import json
import re
import runpy
from decimal import Decimal
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[3]
POOL = ROOT / "ai-ml/azure-ai-foundry-agent-baseline/agent-pool"
CATALOG = ROOT / "catalog/cost-rates.csv"
SNAPSHOT = "2026-12-13"
METERS = {
    "embedding": ("2fce9d54-7736-55e0-893f-fbea923c7e74", "text-embedding-3-large-regional Tokens"),
    "input": ("12a32d2f-9c9b-51dd-bef7-eea0d83a9997", "gpt 4o 1120 Inp regnl Tokens"),
    "output": ("a67dde5a-9919-53ad-8766-f69a0031cab7", "gpt 4o 1120 Outp regnl Tokens"),
}
COUNTS = ["Attempts", "MeteredCalls", "InputTokens", "CachedInputTokens", "OutputTokens"]
FIELDS = ["Month", "Basis", "Role", "Region", "DeploymentType", "Model", "Version", *COUNTS]
# Explicit per-call sensitivity inputs. These are not measured payload sizes.
ASSUMPTIONS = {"embedding": (20, 0), "selector": (500, 10), "specialist": (1000, 250)}


def _prices():
    with CATALOG.open(encoding="utf-8-sig", newline="") as stream:
        rows = list(csv.DictReader(stream, strict=True))
    result = {}
    for key, (meter, name) in METERS.items():
        matches = [r for r in rows if r["meterId"] == meter and r["armRegionName"] == "eastus2"]
        if len(matches) != 1:
            raise ValueError("Expected one East US 2 regional rate per meter.")
        row = matches[0]
        price = Decimal(row["unitPrice"])
        if (
            row["serviceName"] != "Foundry Models"
            or row["productName"] != "Azure OpenAI"
            or row["skuName"] != name.removesuffix(" Tokens")
            or row["meterName"] != name
            or row["currencyCode"] != "USD"
            or row["type"] != "Consumption"
            or row["unitOfMeasure"] != "1K"
            or Decimal(row["tierMinimumUnits"]) != 0
            or not row["effectiveStartDate"]
            or row["effectiveStartDate"][:10] > SNAPSHOT
            or (row["effectiveEndDate"] and row["effectiveEndDate"][:10] < SNAPSHOT)
            or not price.is_finite()
            or price <= 0
        ):
            raise ValueError("Review the token rate snapshot before pricing.")
        result[key] = price / 1000
    return result


def _amount(rates, role, inputs, outputs):
    price = rates["embedding"] if role == "embedding" else rates["input"]
    return price * inputs + rates["output"] * outputs


def _usd(value):
    return format(value.normalize(), "f")


def _pricing():
    return {
        "snapshot": SNAPSHOT,
        "region": "eastus2",
        "deploymentType": "Standard",
        "chatModel": "gpt-4o 2024-11-20",
        "embeddingModel": "text-embedding-3-large 1",
        "meterIds": {key: value[0] for key, value in METERS.items()},
    }


def usage(path):
    """One normalized aggregate per role, for one workload and reporting period."""
    rates = _prices()
    roles = {}
    source = None
    subtotal = Decimal(0)
    missing = 0
    with path.open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream, strict=True)
        if reader.fieldnames != FIELDS:
            raise ValueError("Use the sanitized header in AI.md.")
        for row in reader:
            if (
                not re.fullmatch(r"[1-9][0-9]{3}-(?:0[1-9]|1[0-2])", row["Month"] or "")
                or row["Basis"] not in ("Metered", "Synthetic")
                or (source and source != (row["Month"], row["Basis"]))
            ):
                raise ValueError("Use one month and a single evidence basis per file.")
            source = row["Month"], row["Basis"]
            role = row["Role"]
            if role not in {*ASSUMPTIONS, "intake", "review"} or role in roles:
                raise ValueError("Supply each supported role once.")
            model = (
                ("text-embedding-3-large", "1") if role == "embedding" else ("gpt-4o", "2024-11-20")
            )
            if (row["Region"], row["DeploymentType"], row["Model"], row["Version"]) != (
                "eastus2",
                "Standard",
                *model,
            ):
                raise ValueError("The measured model, version and regional SKU must match AI.md.")
            if None in row or not all(re.fullmatch(r"[0-9]{1,15}", row[k] or "") for k in COUNTS):
                raise ValueError("Use whole nonnegative counts. Unknown counts cannot be priced.")
            attempts, calls, inputs, cached, outputs = (int(row[k]) for k in COUNTS)
            if cached or (role == "embedding" and outputs):
                raise ValueError("Cached input and embedding output are outside this rate set.")
            if (
                not attempts
                or calls > attempts
                or inputs < calls
                or (not calls and (inputs or outputs))
            ):
                raise ValueError("Reconcile attempt, metered call and token totals.")
            # The token columns are totals across calls, never per-call averages.
            amount = _amount(rates, role, inputs, outputs)
            roles[role] = {
                "attempts": attempts,
                "meteredCalls": calls,
                "inputTokens": inputs,
                "outputTokens": outputs,
                "submittedTokenUSD": _usd(amount) if calls else None,
            }
            subtotal += amount
            missing += attempts - calls
    if not roles or (roles.keys() & ASSUMPTIONS.keys() and roles.keys() & {"intake", "review"}):
        raise ValueError("Use one nonempty workload per file.")
    return {
        "scope": "Submitted usage only. Unreported roles and attempts without usage are excluded.",
        "pricing": _pricing(),
        "roles": roles,
        "attemptsWithoutUsage": missing,
        "month": source[0],
        "basis": source[1],
        "submittedTokenUSD": _usd(subtotal)
        if any(r["meteredCalls"] for r in roles.values())
        else None,
    }


def _replay(router, agents, ambiguous=False, failures=0, abstain=False):
    """Exercise the checked-in Router with local doubles for every external service."""
    calls = []

    def invoke(agent, query, history):
        calls.append("specialist")
        if calls.count("specialist") <= failures:
            raise router["Unavailable"]()
        return "fixture"

    def select(query, history, candidates):
        calls.append("selector")
        return "none" if abstain else "inventory-backup"

    def embed(query):
        calls.append("embedding")
        return [1]

    def find(capability, vector, limit):
        return [("inventory-primary", 0.95), ("inventory-backup", 0.94 if ambiguous else 0.75)]

    memory = SimpleNamespace(read=lambda *args: [], append=lambda *args: None)
    model = SimpleNamespace(embed=embed, select=select, invoke=invoke)
    app = router["Router"](agents, SimpleNamespace(find=find), model, memory)
    try:
        app.answer("fixture", "turn", "inventory", "synthetic query")
        outcome = "answered"
    except router["NoMatch"]:
        outcome = "no match"
    except router["Unavailable"]:
        outcome = "unavailable"
    return calls, outcome


def demo():
    rates = _prices()
    router = runpy.run_path(str(POOL / "router.py"))
    agents = router["registry"](json.loads((POOL / "agents.json").read_text(encoding="utf-8")))
    cases = {}
    costs = {role: _amount(rates, role, *counts) for role, counts in ASSUMPTIONS.items()}
    for name, options in {
        "direct": {},
        "ambiguous": {"ambiguous": True},
        "fallback": {"failures": 1},
        "ambiguousFallback": {"ambiguous": True, "failures": 1},
        "abstain": {"ambiguous": True, "abstain": True},
        "outage": {"failures": 2},
    }.items():
        calls, outcome = _replay(router, agents, **options)
        failed = calls.count("specialist") - int(outcome == "answered")
        full = sum(costs[c] for c in calls)
        cases[name] = {
            "observedLocal": {"attempts": calls, "outcome": outcome},
            "syntheticUSDPer1000Turns": {
                "noTokensOnFailure": _usd((full - failed * costs["specialist"]) * 1000),
                "fullTokensOnFailure": _usd(full * 1000),
            },
        }
    return {
        "scope": "Local routing only. Token counts and model choices are synthetic.",
        "pricing": _pricing(),
        "assumedInputOutputPerCall": ASSUMPTIONS,
        "cases": cases,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--demo", action="store_true", help="Replay six synthetic routes locally.")
    mode.add_argument("--usage", type=Path, help="One sanitized aggregate CSV as defined in AI.md.")
    args = parser.parse_args()
    try:
        result = demo() if args.demo else usage(args.usage)
    except (UnicodeError, OSError, csv.Error, ArithmeticError):
        parser.error("Check the file and the pinned rate catalog.")
    except ValueError as error:
        parser.error(str(error))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
