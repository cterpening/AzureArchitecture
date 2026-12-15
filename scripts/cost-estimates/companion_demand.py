"""Illustrative resource quantities and configured alert thresholds for seven companions."""

import ast
import json
from collections import Counter
from decimal import Decimal
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DESKTOP = "compute/azure-virtual-desktop/azure-local"
SAP = "industry/sap-on-azure/suse-automation"
IMS = "database/sql-managed-instance/ims-rehost"
VENDING = "governance/enterprise-scale-landing-zone/examples/subscription-vending"
POWER = "hybrid/azure-migrate/skytap-power"
EXCHANGE = "security/pim-conditional-access/exchange-pilot"
BENCHMARK = "security/defender-for-cloud/workload-benchmark"

# Source guards verify these against the Terraform and the two image download paths.
MAX_SESSIONS = 10
ALERT_PERCENT = 80
IMAGE_READS = 2


def _json(path, source):
    return json.loads((ROOT / path / source).read_text(encoding="utf-8"))


def _trace():
    # The drill runs local compilers at import time. Read only its literal EXPECTED list.
    tree = ast.parse((ROOT / IMS / "tests/drill.py").read_text(encoding="utf-8"))
    (trace,) = [
        node.value
        for node in tree.body
        if isinstance(node, ast.Assign)
        and any(isinstance(t, ast.Name) and t.id == "EXPECTED" for t in node.targets)
    ]
    return ast.literal_eval(trace)


def shortfalls(pilot, emergency, exchange, entra):
    """Count distinct in-scope users and uncovered seats for each product separately."""
    users = set(pilot).difference(emergency)
    return len(users), len(users.difference(exchange)), len(users.difference(entra))


def scenarios():
    rows = []

    def add(path, source, driver, scenario, quantity, unit, assumptions, exclusions):
        rows.append(
            {
                "path": path,
                "driver": driver,
                "scenario": scenario,
                "quantity": quantity,
                "unit": unit,
                "assumptions": assumptions,
                "source": f"{path}/{source}",
                "exclusions": exclusions,
            }
        )

    for sessions in (10, 11, 25):
        add(
            DESKTOP,
            "main.tf",
            "Minimum session hosts",
            f"{sessions} concurrent sessions",
            (sessions + MAX_SESSIONS - 1) // MAX_SESSIONS,
            "hosts",
            f"All pooled hosts available at {MAX_SESSIONS} sessions each.",
            "HA reserve, performance headroom, active vCPU time and licenses.",
        )

    hosts = _json(SAP, "profile.example.json")["hosts"]
    count = len({h["vm"].casefold() for h in hosts})
    for hours in (4, 24):
        add(
            SAP,
            "profile.example.json",
            "Rehearsal runtime",
            f"{hours} hours",
            count * hours,
            "VM-hours",
            f"All {count} profile VMs run throughout one rehearsal.",
            "Existing uptime, VM sizes, HA, media and SUSE or SAP licensing.",
        )

    calls = len(_trace())
    for runs in (1, 100):
        add(
            IMS,
            "tests/drill.py",
            "DL/I calls",
            f"{runs} isolated " + ("replay" if runs == 1 else "replays"),
            calls * runs,
            "calls",
            f"{calls} expected trace entries per clean replay, including misses.",
            "SQL statements, CPU usage, instance headroom and data or log growth.",
        )

    for name in ("app-test", "app-prod"):
        source = f"fixtures/approved/{name}.json"
        budget = _json(VENDING, source)["budgetAmount"]
        add(
            VENDING,
            source,
            "Actual cost alert threshold",
            name,
            Decimal(str(budget)) * ALERT_PERCENT / 100,
            "billing currency units",
            f"Monthly actual cost must exceed {ALERT_PERCENT}% of the {budget} budget.",
            "Actual charges, resource inventory and shared services.",
        )

    for gib in (10, 100):
        add(
            POWER,
            "transfer.py",
            "Image payload read back",
            f"{gib} GiB image",
            gib * 2**30 * IMAGE_READS,
            "bytes",
            "One fresh upload, one full verification read and one full restore read.",
            "Upload bytes, manifests, retries, transactions, network route and Power quote.",
        )

    for members, overlap, mail, access in ((10, 1, 7, 8), (25, 2, 20, 18)):
        # Synthetic IDs only. One emergency account in each example is outside the pilot.
        users, mail_gap, access_gap = shortfalls(
            range(1, members + 1),
            range(members - overlap + 1, members + 2),
            range(1, mail + 1),
            range(1, access + 1),
        )
        for product, covered, gap in (
            ("Exchange Online", mail, mail_gap),
            ("Entra Conditional Access", access, access_gap),
        ):
            add(
                EXCHANGE,
                "terraform/main.tf",
                product + " shortfall",
                f"{members} pilot members",
                gap,
                "seats",
                f"Emergency group overlap is {overlap}. Existing coverage for {covered} of {users}.",
                "Suite terms, Intune, witness mailbox and users outside the pilot.",
            )

    controls = _json(BENCHMARK, "controls.json")
    checks = Counter(t for control in controls for t in set(control["resourceTypes"]))
    vm, account = (
        checks["Microsoft.Compute/virtualMachines"],
        checks["Microsoft.Storage/storageAccounts"],
    )
    for pairs in (1, 10):
        add(
            BENCHMARK,
            "controls.json",
            "Applicable control reviews",
            f"{pairs} VM and storage " + ("pair" if pairs == 1 else "pairs"),
            pairs * (vm + account),
            "checks",
            f"One evidence pass with {vm} checks per Linux VM and {account} per storage account.",
            "Billable plan coverage, scans, remediation, backup and monitoring.",
        )
    return rows
