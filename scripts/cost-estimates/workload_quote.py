"""Create a workload input, query itemized retail meters and explain unresolved charges."""

import argparse
import csv
import io
import json
import re
import sys
from decimal import ROUND_HALF_UP, Decimal, localcontext
from pathlib import Path

from quote_profiles import BASES, PROFILES, SIZES
from quote_rates import SNAPSHOT, RateBook, RateError

ROOT = Path(__file__).resolve().parents[2]
REPORT = ROOT / "catalog" / "cost-workload-quotes.csv"


def profile_for(case):
    for alias, profile in PROFILES.items():
        if case in (alias, profile.path):
            return alias, profile
    raise ValueError("Unknown case. Use the list command to choose an ID or path.")


def template(case, basis, size=None):
    _, profile = profile_for(case)
    if basis not in BASES or (size is not None and size not in SIZES):
        raise ValueError("Choose standalone or incremental and an optional S, M, L or XL example.")
    inputs = {}
    for item in profile.items:
        entry = dict(quantity=item.sample(basis, size), unit=item.unit, description=item.hint)
        if item.prior:
            entry["prior"] = 0 if size is not None else None
        if not item.meters:
            entry.update(unitUSD=None, source=None)
        inputs[item.key] = entry
    return dict(
        case=profile.path,
        basis=basis,
        region=profile.region,
        example=size,
        scope=profile.scope,
        inputs=inputs,
    )


def money(value):
    if value is None:
        return None
    if 0 < value < Decimal("0.01"):
        return format(value, "f")
    return format(value.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP), "f")


def number(value, whole=False):
    if type(value) not in (str, int, Decimal):
        return None
    raw = str(value)
    if type(value) is str and not re.fullmatch(r"[0-9]+(?:\.[0-9]+)?", raw):
        return None
    amount = Decimal(raw)
    if not amount.is_finite() or not 0 <= amount < 10**16 or amount.as_tuple().exponent < -12:
        return None
    if whole and amount != amount.to_integral_value():
        return None
    return amount or Decimal(0)


def convert(quantity, factor):
    if factor == "1/24":
        return quantity / 24
    return quantity * Decimal(factor)


def _line(item, fields, profile, basis, book, issues):
    start = len(issues)
    prefix = "inputs." + item.key

    def issue(key, kind, detail):
        issues.append(
            dict(
                field=prefix + ("." + key if key else ""), kind=kind, unit=item.unit, action=detail
            )
        )

    row = dict(
        key=item.key,
        unit=item.unit,
        description=item.hint,
        monthlyUSD=None,
        pricing="retail" if item.meters else "supplied",
    )
    if not isinstance(fields, dict):
        issue("", "invalid", "Use a quantity object from the template.")
        return row
    allowed = {"unit", "quantity", "description"}
    if item.prior:
        allowed.add("prior")
    if not item.meters:
        allowed.update(("unitUSD", "source"))
    for name in sorted(fields.keys() - allowed):
        issue(name, "unknown", "Remove the unexpected field or correct its name.")
    if fields.get("unit", item.unit) != item.unit:
        issue("unit", "invalid", f"Convert the quantity to {item.unit} before pricing.")
    if fields.get("description", item.hint) != item.hint:
        issue(
            "description", "invalid", "Check the service and use the current template description."
        )

    def read(key, guidance, whole=False):
        value = fields.get(key)
        result = number(value, whole)
        if result is None:
            if value is None or value == "":
                issue(key, "missing", guidance)
            else:
                kind = "whole number" if whole else "decimal"
                issue(
                    key,
                    "invalid",
                    f"Use a nonnegative {kind} with at most 16 integer and 12 fractional digits. "
                    + guidance,
                )
        return result

    qty = read("quantity", item.hint, item.whole)
    row["quantity"] = qty
    if item.unit == "monthly allocation" and qty not in (None, 0, 1):
        issue(
            "quantity",
            "invalid",
            "Enter 1 and put the full monthly amount in the price field, or 0 if covered.",
        )
    if (
        basis == "standalone"
        and qty == 0
        and item.shared is not None
        and item.medium != "0"
        and item.key != "captureUnitHours"
    ):
        issue(
            "quantity",
            "invalid",
            "Include provisioned capacity for standalone pricing. Select incremental if existing capacity covers this service.",
        )
    prior = Decimal(0)
    if item.prior:
        if qty != 0 or fields.get("prior") is not None:
            prior = read(
                "prior",
                "Enter other usage already applied to this tier in the same billing scope and month. Enter 0 if none.",
            )
        row["prior"] = prior
    if not item.meters:
        source = fields.get("source")
        if not isinstance(source, str) or not source.strip():
            issue(
                "source",
                "missing",
                "Provide a quote reference or explain why this cost is covered.",
            )
        price = Decimal(0)
        if qty != 0 or fields.get("unitUSD") is not None:
            price = read(
                "unitUSD",
                "Provide the applicable USD rate per listed unit, after existing coverage.",
            )
        if len(issues) == start:
            row.update(source=source, unitUSD=price, monthlyUSD=qty * price)
    elif len(issues) == start:
        meters = []
        for spec in item.meters:
            try:
                result = book.price(
                    spec.id,
                    spec.region or profile.region,
                    spec.unit,
                    convert(qty, spec.factor),
                    convert(prior, spec.factor),
                    sku_id=spec.sku,
                )
                meters.append(result)
            except RateError as error:
                issue(
                    "",
                    "rate",
                    f"{spec.id} in {spec.region or profile.region} ({spec.unit}). {error}",
                )
        # Linked components such as worker CPU and memory form one price.
        if len(issues) == start:
            row.update(meters=meters, monthlyUSD=sum(m["usd"] for m in meters))
    return row


def estimate(request, book=None):
    if not isinstance(request, dict):
        raise ValueError("Supply one JSON object from the template command.")
    alias, profile = profile_for(request.get("case"))
    example = request.get("example")
    if example is not None and example not in tuple(SIZES):
        raise ValueError("Check the example label. Use S, M, L, XL or null.")
    basis = request.get("basis")
    if basis not in BASES:
        raise ValueError("Choose basis standalone or incremental before assigning capacity.")
    allowed = {"case", "basis", "region", "example", "inputs", "scope"}
    if request.keys() - allowed:
        raise ValueError(
            "Unexpected top-level field. Allowed fields are case, basis, region, example, scope and inputs."
        )
    if request.get("scope", profile.scope) != profile.scope:
        raise ValueError("Service scope changed. Review the current case template before pricing.")
    inputs = request.get("inputs", {})
    if not isinstance(inputs, dict):
        raise ValueError("Use a JSON object for inputs.")
    if request.get("region") != profile.region:
        raise ValueError(
            f"Confirm region {profile.region} for {alias}. Other regions require separately verified meters."
        )
    issues = []
    for name in sorted(inputs.keys() - {item.key for item in profile.items}):
        issues.append(
            dict(
                field="inputs." + name,
                kind="unknown",
                action="Use a listed input key from this case's template.",
            )
        )
    if book is None:
        book = RateBook()
    with localcontext() as ctx:
        ctx.prec = 60
        lines = [
            _line(item, inputs.get(item.key, {}), profile, basis, book, issues)
            for item in profile.items
        ]
        values = [r["monthlyUSD"] for r in lines if r["monthlyUSD"] is not None]
        total = sum(values) if values else None
        return dict(
            case=profile.path,
            id=alias,
            basis=basis,
            region=profile.region,
            example=example,
            currency="USD",
            period="month",
            snapshot=SNAPSHOT,
            scope=profile.scope,
            status="incomplete" if issues else "priced within listed scope",
            pricedLines=len(values),
            knownSubtotalUSD=money(total),
            totalUSD=None if issues else money(total),
            issues=issues,
            lines=lines,
        )


def compare(case=None, book=None):
    if book is None:
        book = RateBook()
    aliases = [profile_for(case)[0]] if case else sorted(PROFILES)
    for alias in aliases:
        for basis in BASES:
            for size in SIZES:
                result = estimate(template(alias, basis, size), book)
                problems = [x for x in result["issues"] if x["kind"] != "missing"]
                if problems:
                    raise ValueError(
                        f"Check the {alias} {size} comparison. {problems[0]['action']}"
                    )
                yield dict(
                    Path=result["case"],
                    Id=alias,
                    Basis=basis,
                    Size=size,
                    Region=result["region"],
                    KnownMonthlyUSD=result["knownSubtotalUSD"],
                    TotalMonthlyUSD=result["totalUSD"],
                    PricedLines=result["pricedLines"],
                    UnpricedInputs=" | ".join(
                        l["key"] for l in result["lines"] if l["monthlyUSD"] is None
                    ),
                    Assumptions=result["scope"],
                )


def render(rows):
    rows = list(rows)
    stream = io.StringIO()
    writer = csv.DictWriter(stream, fieldnames=list(rows[0]), lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    return stream.getvalue()


def unique(pairs):
    obj = dict(pairs)
    if len(obj) != len(pairs):
        raise ValueError("Duplicate JSON field. Supply each input once.")
    return obj


def read_input(text):
    return json.loads(
        text,
        parse_float=Decimal,
        parse_int=Decimal,
        parse_constant=Decimal,
        object_pairs_hook=unique,
    )


def encode(obj):
    return json.dumps(obj, default=lambda d: format(d, "f"), indent=2, allow_nan=False) + "\n"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    commands.add_parser("list", help="Show case IDs, paths and supported regions")
    form = commands.add_parser("template", help="Create a blank or modeled JSON request")
    form.add_argument("case")
    form.add_argument("--basis", required=True, choices=BASES)
    form.add_argument("--size", choices=SIZES, help="Fill illustrative usage quantities only")
    quote = commands.add_parser("estimate", help="Price one JSON request")
    quote.add_argument("file", help="Request path, or - for standard input")
    quote.add_argument(
        "--live", action="store_true", help="Require live Azure agreement for each retail schedule"
    )
    table = commands.add_parser("compare", help="Print standalone and incremental examples as CSV")
    table.add_argument("case", nargs="?")
    commands.add_parser("check", help="Check the tracked comparison report")
    for command in (form, quote, table):
        command.add_argument(
            "--output", type=Path, help="Create a new file instead of writing to standard output"
        )
    args = parser.parse_args(argv)
    status = 0
    try:
        if args.action == "list":
            output = encode(
                {
                    key: dict(path=p.path, region=p.region, scope=p.scope)
                    for key, p in PROFILES.items()
                }
            )
        elif args.action == "template":
            output = encode(template(args.case, args.basis, args.size))
        elif args.action == "estimate":
            text = (
                sys.stdin.read()
                if args.file == "-"
                else Path(args.file).read_text(encoding="utf-8-sig")
            )
            result = estimate(read_input(text), RateBook(live=args.live))
            output = encode(result)
            if result["issues"]:
                status = 1
        elif args.action == "compare":
            output = render(compare(args.case))
        else:
            if REPORT.read_text(encoding="utf-8") != render(compare()):
                raise ValueError(
                    "Stale quote examples. Compare the offline output with the tracked CSV."
                )
            output = "Workload comparisons match the saved report.\n"
        if getattr(args, "output", None):
            with args.output.open("x", encoding="utf-8", newline="\n") as dest:
                dest.write(output)
        else:
            sys.stdout.write(output)
    except (OSError, ValueError, ArithmeticError, RecursionError) as exc:
        parser.error(str(exc))
    return status


if __name__ == "__main__":
    sys.exit(main())
