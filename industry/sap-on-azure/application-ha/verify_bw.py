"""Reconcile an annual BW/4HANA analytic query with an independently recorded transaction count."""

import argparse
from decimal import Decimal, InvalidOperation
import os
import re
from urllib.parse import urlencode

from verify_service import get_entity


def annual_volume(
    origin, ca, token, service, entity, year_field, count_field, year, expected
):
    identifiers = (service, entity, year_field, count_field)
    if not all(re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", item) for item in identifiers):
        raise ValueError(
            "Use the exact OData identifiers from the published query metadata."
        )
    if not re.fullmatch(r"[0-9]{4}", year) or expected < 0 or year_field == count_field:
        raise ValueError(
            "Use a fiscal year, a nonnegative count and distinct query fields."
        )
    query = urlencode(
        {
            "$select": year_field + "," + count_field,
            "$filter": f"{year_field} eq '{year}'",
            "$format": "json",
        }
    )
    result = get_entity(
        origin, f"/sap/opu/odata/sap/{service}/{entity}?" + query, ca, token
    )
    rows = result.get("results", [])
    if len(rows) != 1 or result.get("__next") or str(rows[0].get(year_field)) != year:
        raise ValueError(
            "Expected a single aggregate row for the requested fiscal year."
        )
    try:
        value = Decimal(str(rows[0][count_field]))
    except (KeyError, InvalidOperation) as exc:
        raise ValueError("BW returned an invalid transaction count.") from exc
    if not value.is_finite() or value != expected:
        raise ValueError(
            "The BW result differs from the independently reconciled source count."
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--origin", required=True)
    parser.add_argument(
        "--ca", help="Private CA PEM, or use the operating system trust store."
    )
    parser.add_argument("--service", required=True)
    parser.add_argument("--entity", required=True)
    parser.add_argument("--year-field", required=True)
    parser.add_argument("--count-field", required=True)
    parser.add_argument("--year", required=True)
    parser.add_argument("--expected", required=True, type=int)
    args = parser.parse_args()
    annual_volume(
        args.origin,
        args.ca,
        os.getenv("SAP_ACCESS_TOKEN"),
        args.service,
        args.entity,
        args.year_field,
        args.count_field,
        args.year,
        args.expected,
    )
    print(
        "The authenticated BW/4HANA annual transaction volume matched the independently recorded count."
    )
