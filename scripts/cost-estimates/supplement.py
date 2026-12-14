"""Review private USD charges against one starter's offline estimate."""

import argparse
import csv
import json
import re
from datetime import date
from decimal import ROUND_HALF_UP, Decimal, localcontext
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FIELDS = [
    "Case",
    "ChargeId",
    "Action",
    "ResourceId",
    "Unit",
    "Quantity",
    "UnitPrice",
    "Period",
    "Currency",
    "ValidFrom",
    "ValidThrough",
    "Source",
]
PER_YEAR = {"Hour": 8760, "Day": 365, "Month": 12, "Year": 1}
ZERO = Decimal(0)


def _date(value):
    try:
        if re.fullmatch(r"\d{4}-\d{2}-\d{2}", value):
            return date.fromisoformat(value)
    except ValueError:
        pass
    raise ValueError("Use a valid date in YYYY-MM-DD format.")


def _amount(value):
    """Require plain, nonnegative amounts. An explicit zero is valid."""
    if not re.fullmatch(r"[0-9]{1,15}(?:\.[0-9]{1,12})?", value):
        raise ValueError("Use nonnegative decimal amounts without symbols or separators.")
    return Decimal(value)


def _money(value):
    if value is None:
        return None
    if 0 < value < Decimal("0.005"):
        return (
            format(value, ".6f") if value >= Decimal("0.000001") else format(value.normalize(), "f")
        )
    return str(value.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP))


def _periods(annual):
    if annual is None:
        return None
    return {"day": _money(annual / 365), "month": _money(annual / 12), "year": _money(annual)}


def _csv(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream, strict=True))


def _cost(value):
    if not isinstance(value, Decimal) or not value.is_finite() or value < 0:
        raise ValueError("Invalid replay amount.")
    return value


def _replay(path, inventory):
    # Match the actual inventory, including the pilot's unprefixed resource IDs.
    data = json.loads(path.read_text(encoding="utf-8-sig"), parse_int=Decimal, parse_float=Decimal)
    expected = {r["ResourceId"]: r for r in inventory}
    if (
        not isinstance(data, dict)
        or data.get("schemaVersion") != 1
        or not isinstance(data.get("rows"), list)
    ):
        raise ValueError("Expected a version 1 estimator rows.json file.")
    amounts = {}
    for row in data["rows"]:
        key = row.get("resourceId")
        if not key or key not in expected or key in amounts:
            raise ValueError("Use one complete case replay without extra or duplicate resources.")
        item = expected[key]
        place = item.get("Region") or item.get("TrafficZone") or item.get("BillingZone")
        if (
            row.get("status") != "priced"
            or row.get("currency") != "USD"
            or item["Currency"] != "USD"
            or row.get("scenarioName") != item["ScenarioName"]
            or row.get("serviceId") != item["ServiceId"]
            or not place
            or str(row.get("region")).casefold() != place.casefold()
            or row.get("warnings")
            or row.get("errors")
            or row.get("unmatchedMeterCount")
            or not row.get("components")
        ):
            raise ValueError("Review replay status, identity, region, currency and warnings.")
        total = _cost(row.get("totalMonthlyCost"))
        subtotal = ZERO
        for component in row["components"]:
            if component.get("matched") is not True or not component.get("rateBands"):
                raise ValueError("Replay contains unresolved components.")
            bands = sum(
                _cost(b.get("billedQuantity")) * _cost(b.get("unitPrice"))
                for b in component["rateBands"]
            )
            if abs(bands - _cost(component.get("monthlyCost"))) > Decimal("0.0000001"):
                raise ValueError("Replay rate bands disagree with the component amount.")
            subtotal += bands
        if abs(total - subtotal) > Decimal("0.0000001"):
            raise ValueError("Replay components disagree with the monthly amount.")
        amounts[key] = total
    if len(amounts) != len(inventory):
        raise ValueError("Replay does not cover every inventory resource exactly once.")
    return amounts


def _base(case, rows, base_date):
    matches = [r for r in _csv(ROOT / "catalog/cost-estimates.csv") if r["Path"] == case]
    if len(matches) != 1 or matches[0]["Currency"] != "USD":
        raise ValueError("Select one exact USD case path from the catalog.")
    entry = matches[0]
    if entry["Status"] == "Blocked":
        if rows or base_date or entry["PricedRows"] != "0" or entry["PricedSubtotalMonth"]:
            raise ValueError("Blocked cases have no base. Omit --rows and --base-date.")
        return entry, {}
    if entry["Status"] != "Partial" or not rows:
        raise ValueError("A partial case requires --rows from its single-case replay.")
    inventory = _csv(ROOT / case / "examples/cost-estimate/inventory.csv")
    if not inventory or len(inventory) != int(entry["PricedRows"]):
        raise ValueError("The checked-in inventory disagrees with the catalog.")
    base = _replay(rows, inventory)
    if not base_date:
        monthly = sum(base.values(), ZERO).quantize(Decimal("0.000000001"))
        places = Decimal("0.000001" if 0 < monthly < Decimal("0.005") else "0.01")
        if monthly.quantize(places, rounding=ROUND_HALF_UP) != _amount(
            entry["PricedSubtotalMonth"]
        ):
            raise ValueError("Published subtotal mismatch. Verify the replay and its price date.")
    return entry, base


def _charges(path, case, when, base):
    # A priced Terraform address can have several numbered base rows.
    def address(value):
        return re.sub(r"#\d+$", "", value.casefold().removeprefix(case.casefold() + "/"))

    reserved = {address(key) for key in base}
    ids, targets = set(), set()
    with path.open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream, strict=True)
        if sorted(reader.fieldnames or []) != sorted(FIELDS):
            raise ValueError("Use each template column exactly once and no other columns.")
        for i, raw in enumerate(reader, 2):
            if None in raw or None in raw.values():
                raise ValueError(f"Row {i} has an invalid number of columns.")
            row = {k: v.strip() for k, v in raw.items()}
            missing = [k for k in FIELDS if not row[k] and k not in ("Quantity", "UnitPrice")]
            if missing:
                raise ValueError(f"Supply {', '.join(missing)} in row {i}.")
            if row["Case"] != case or row["Currency"] != "USD":
                raise ValueError(f"Check case and USD currency in row {i}.")
            if not _date(row["ValidFrom"]) <= when <= _date(row["ValidThrough"]):
                raise ValueError(f"Row {i} is outside the selected date or has reversed dates.")
            if row["Period"] not in PER_YEAR or row["Action"] not in ("Add", "Replace"):
                raise ValueError(f"Unsupported period or action in row {i}.")
            key = row["ResourceId"]
            replace = row["Action"] == "Replace"
            if replace and key not in base:
                raise ValueError(f"Replacement in row {i} needs an exact priced ResourceId.")
            if not replace and address(key) in reserved:
                raise ValueError(f"Addition in row {i} overlaps a priced resource.")
            target = key.casefold() if replace else address(key)
            charge = row["ChargeId"].casefold()
            if charge in ids or target in targets:
                raise ValueError(f"Duplicate charge or target in row {i}.")
            ids.add(charge)
            targets.add(target)
            qty = _amount(row["Quantity"]) if row["Quantity"] else None
            rate = _amount(row["UnitPrice"]) if row["UnitPrice"] else None
            annual = None if qty is None or rate is None else qty * rate * PER_YEAR[row["Period"]]
            yield row, annual
        if not ids:
            raise ValueError("The supplemental CSV has no charges.")


def review(case, charges, as_of, rows=None, base_date=None):
    """Compute an independent, incomplete subtotal. Round only displayed amounts."""
    with localcontext() as context:
        context.prec = 64
        entry, base = _base(case, rows, base_date)
        when = _date(as_of)
        if base and _date(base_date or entry["Snapshot"]) > when:
            raise ValueError("The replay price date is later than the review date.")
        retained = dict(base)
        changes = []
        known = []
        for row, annual in _charges(charges, case, when, base):
            key = row["ResourceId"]
            removed = retained.pop(key) if row["Action"] == "Replace" else None
            if annual is not None:
                known.append(annual)
            changes.append(
                {
                    "chargeId": row["ChargeId"],
                    "action": row["Action"],
                    "resourceId": key,
                    "unit": row["Unit"],
                    "period": row["Period"],
                    "validFrom": row["ValidFrom"],
                    "validThrough": row["ValidThrough"],
                    "removedBaseMonth": _money(removed),
                    "amountUSD": _periods(annual),
                    "missing": [k for k in ("Quantity", "UnitPrice") if not row[k]],
                }
            )
        fixed = sum(retained.values(), ZERO) * 12
        supplements = sum(known, ZERO)
        return {
            "case": case,
            "asOf": as_of,
            "currency": "USD",
            "baseStatus": entry["Status"],
            "baseScope": entry["Scope"],
            "snapshot": entry["Snapshot"],
            "baseDate": (base_date or entry["Snapshot"]) if base else None,
            "alternateReplay": bool(base_date),
            "complete": False,
            "baseUSD": _periods(sum(base.values(), ZERO) * 12) if base else None,
            "retainedBaseUSD": _periods(fixed) if retained else None,
            "knownChargesUSD": _periods(supplements) if known else None,
            "knownSubtotalUSD": _periods(fixed + supplements) if retained or known else None,
            "missingCharges": len(changes) - len(known),
            "changes": changes,
        }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("case", help="Exact Path in catalog/cost-estimates.csv")
    parser.add_argument("charges", type=Path, help="Private supplemental CSV")
    parser.add_argument("--as-of", required=True, help="Review date YYYY-MM-DD")
    parser.add_argument("--rows", type=Path, help="Single-case rows.json for a partial case")
    parser.add_argument("--base-date", help="Price date YYYY-MM-DD for an alternate replay")
    parser.add_argument(
        "--output", type=Path, required=True, help="New private JSON outside this checkout"
    )
    args = parser.parse_args()
    try:
        if args.output.resolve().is_relative_to(ROOT):
            raise ValueError("Choose a private output outside the architecture checkout.")
        report = review(args.case, args.charges, args.as_of, args.rows, args.base_date)
        with args.output.open("x", encoding="utf-8") as stream:
            json.dump(report, stream, indent=2, allow_nan=False)
            stream.write("\n")
    except (
        OSError,
        csv.Error,
        UnicodeError,
        json.JSONDecodeError,
        KeyError,
        TypeError,
        AttributeError,
        ArithmeticError,
    ):
        parser.error("Check input formats and choose a writable, unused private output path.")
    except ValueError as error:
        parser.error(str(error))
    print(f"Partial review saved. Unresolved supplemental charges {report['missingCharges']}.")


if __name__ == "__main__":
    main()
