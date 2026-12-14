"""Build the cost review index from the published comparison."""

import csv
from pathlib import Path

import blocked
import limited

LIMITED = {"Log ingestion only", "Logs or secrets only"}
BROADER = {"Capacity only", "Capacity + examples", "Example usage only"}


def _link(row):
    return f"[{row['Path']}](../{row['Details']})"


def _location(row):
    region = row.get("Region") or "Unresolved"
    return region + (" (test input)" if row.get("TestInputs") == "Yes" else "")


def write_report(folder: Path) -> None:
    """Write cost-blockers.md using current scopes and the original case guidance."""
    with (folder / "cost-estimates.csv").open(encoding="utf-8-sig", newline="") as stream:
        rows = list(csv.DictReader(stream, strict=True))
    if not rows:
        raise ValueError("The cost comparison has no cases")

    guidance = blocked.GUIDANCE | limited.GUIDANCE
    missing, narrow, recovered = [], [], []
    seen = set()
    for row in sorted(rows, key=lambda r: r["Path"]):
        case, status, scope = row["Path"], row["Status"], row["Scope"]
        if not case or not row["Details"]:
            raise ValueError("Each case needs a path and a details link")
        if case in seen:
            raise ValueError(f"Duplicate cost comparison case {case}")
        seen.add(case)
        if status == "Blocked" and scope == "No priced rows":
            missing.append(row)
        elif status == "Partial" and scope in LIMITED:
            narrow.append(row)
        elif status == "Partial" and scope in BROADER:
            if case in guidance:
                recovered.append(row)
            continue
        else:
            raise ValueError(f"Unexpected cost coverage for {case} ({status}, {scope})")
        if not guidance.get(case):
            raise ValueError(f"Missing sizing guidance for {case}")

    unresolved = sum(row.get("Region") in ("", None, "Unresolved") for row in missing)
    lines = [
        "# Cost estimates that need more inputs",
        "",
        f"The [comparison](cost-estimates.md) lists {len(rows)} deployment scenarios. "
        "This index highlights cases with missing or limited prices and cases that gained "
        "coverage. Open each case to see the source files and quantities.",
        "",
        "| Review group | Cases |",
        "|---|---:|",
        f"| [Blocked estimates](#blocked-estimates) | {len(missing)} |",
        f"| [Logs or secrets only](#logs-or-secrets-only) | {len(narrow)} |",
        f"| [Broader coverage](#broader-coverage) | {len(recovered)} |",
        "",
        "**Partial** means the subtotal covers only the listed charges. "
        "Missing amounts remain unknown. Test inputs are examples. "
        "Confirm the deployment region and count shared resources and allowances once.",
        "",
        (
            "Find the [source and unit for each missing input](../scripts/cost-estimates/evidence-plan.csv). "
            "The [pre-deployment guide](../scripts/cost-estimates/EVIDENCE.md) describes "
            "alternative configurations and offline usage calculations."
        ),
        "",
        "Use the [sizing guide](../scripts/cost-estimates/SIZING.md) to replace sample "
        "quantities with measured usage. Follow the "
        "[supplemental charges guide](../scripts/cost-estimates/SUPPLEMENTAL.md) "
        "to add an unpriced item or replace a priced row with a private quote.",
        "",
        "## Blocked estimates",
        "",
        "These deployments have no priced rows. Start with the inputs below before "
        "building a subtotal. "
        f"**Blocked cases with an unresolved region — {unresolved}.** "
        "For those cases, get the target location from the approved plan or the owner of "
        "the existing host, database or cluster. Check each recovery location separately. "
        "For a global service, confirm the applicable billing zone or contract scope.",
        "",
    ]
    if missing:
        lines += ["| Case | Location evidence | Inputs to collect |", "|---|---|---|"]
        for row in missing:
            lines.append(f"| {_link(row)} | {_location(row)} | {guidance[row['Path']]} |")
    else:
        lines.append("No blocked cases in this comparison.")

    lines += [
        "",
        "## Logs or secrets only",
        "",
        "These partial estimates cover log ingestion, secret operations or both. "
        "Replace the corresponding example when you measure those quantities. "
        "Size the main workload separately.",
        "",
    ]
    if narrow:
        lines += [
            "| Case | Location evidence | Priced scope | Inputs to collect |",
            "|---|---|---|---|",
        ]
        for row in narrow:
            lines.append(
                f"| {_link(row)} | {_location(row)} | {row['Scope']} | {guidance[row['Path']]} |"
            )
    else:
        lines.append("No cases are limited to these charges.")

    lines += [
        "",
        "## Broader coverage",
        "",
        "These previously blocked or limited cases now include other charges. "
        "They remain partial. Use the linked breakdown to identify what is still missing "
        "and avoid adding any listed charge twice.",
        "",
    ]
    if recovered:
        lines += ["| Case | Previous coverage | Current scope |", "|---|---|---|"]
        for row in recovered:
            before = "Blocked" if row["Path"] in blocked.GUIDANCE else "Logs or secrets only"
            lines.append(f"| {_link(row)} | {before} | {row['Scope']} |")
    else:
        lines.append("No cases have moved into this group.")
    (folder / "cost-blockers.md").write_text(
        "\n".join(lines) + "\n", encoding="utf-8", newline="\n"
    )
