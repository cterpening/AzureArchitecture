"""Check pinned USD Consumption schedules, without rewriting historical estimates."""

import argparse
import csv
import json
import re
import time
from collections import Counter, defaultdict
from datetime import UTC, date, datetime
from decimal import Decimal, InvalidOperation
from http.client import HTTPException
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import urlencode, urlsplit
from urllib.request import HTTPRedirectHandler, build_opener

ROOT = Path(__file__).resolve().parents[2]
SOURCES = (
    "catalog/cost-rates.csv",
    "web/signalr-realtime/examples/cost-estimate/retail.csv",
    "scripts/cost-estimates/usage-rates.csv",
    "scripts/cost-estimates/optional-rates.csv",
    "scripts/cost-estimates/example-rates.csv",
    "scripts/cost-estimates/pilots/fixtures/replication-rates.csv",
    "scripts/cost-estimates/pilots/fixtures/retention-rates.csv",
)
ENDPOINT = "https://prices.azure.com/api/retail/prices"
BATCH = 16
MAX_REQUESTS = 64
IDENTITY = ("armRegionName", "meterId", "skuId", "meterName")
METADATA = ("productId", "serviceName", "productName", "skuName", "armSkuName")
DATES = ("effectiveStartDate", "effectiveEndDate")


def normalize(row, *, live=False):
    """Keep decimal precision and compare effective timestamps as UTC instants."""
    if row.get("type") != "Consumption" or row.get("currencyCode") != "USD":
        raise ValueError("expected USD Consumption")
    rate = {k: row.get(k) for k in (*IDENTITY, *METADATA, "unitOfMeasure")}
    rate["armSkuName"] = rate["armSkuName"] or ""
    for key, value in rate.items():
        if not isinstance(value, str) or (key != "armSkuName" and not value.strip()):
            raise ValueError(f"missing or invalid {key}")
    if not re.fullmatch(r"[a-zA-Z0-9 -]{1,50}", rate["armRegionName"]) or not re.fullmatch(
        r"[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}", rate["meterId"]
    ):
        raise ValueError("invalid region or meter ID")
    numbers = ("tierMinimumUnits", "unitPrice")
    if live:
        numbers += ("retailPrice",)
        rate["isPrimaryMeterRegion"] = row.get("isPrimaryMeterRegion")
    for key in numbers:
        try:
            number = Decimal(str(row.get(key)))
        except InvalidOperation as exc:
            raise ValueError(f"invalid {key}") from exc
        if not number.is_finite() or number < 0:
            raise ValueError(f"invalid {key}")
        rate[key] = number
    for key in DATES:
        value = row.get(key)
        if key == "effectiveEndDate" and value in ("", None):
            rate[key] = None
            continue
        instant = datetime.fromisoformat(str(value))
        if instant.tzinfo is None:
            raise ValueError(f"missing time zone in {key}")
        rate[key] = instant.astimezone(UTC)
    if rate["effectiveEndDate"] and rate["effectiveEndDate"] <= rate["effectiveStartDate"]:
        raise ValueError("end must be later than start")
    return rate


def load_schedules():
    # Keep separate copies in different files. An omitted band in one must remain visible.
    schedules = defaultdict(dict)
    for source in SOURCES:
        with (ROOT / source).open(encoding="utf-8-sig", newline="") as stream:
            reader = csv.DictReader(stream, strict=True)
            if not reader.fieldnames or len(set(reader.fieldnames)) != len(reader.fieldnames):
                raise ValueError(f"{source} has missing or duplicate headers")
            count = 0
            for row in reader:
                count += 1
                try:
                    if None in row or None in row.values():
                        raise ValueError("malformed CSV row")
                    rate = normalize(row)
                    bands = schedules[source, *(rate[k] for k in IDENTITY)]
                    tier = rate["tierMinimumUnits"]
                    if tier in bands:
                        raise ValueError(f"duplicate tier {tier}")
                    bands[tier] = dict(rate, source=source, line=reader.line_num)
                except ValueError as exc:
                    raise ValueError(f"{source}:{reader.line_num} {exc}") from exc
            if not count:
                raise ValueError(f"{source} has no rates")
    for bands in schedules.values():
        first = next(iter(bands.values()))
        if 0 not in bands or any(
            r[k] != first[k]
            for r in bands.values()
            for k in (*METADATA, "unitOfMeasure", "effectiveStartDate")
        ):
            raise ValueError(f"{first['source']}:{first['line']} incomplete or inconsistent tiers")
    return list(schedules.values())


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


class RetailClient:
    def __init__(self):
        self.requests = 0
        self.opener = build_opener(NoRedirect)

    def page(self, url):
        parts = urlsplit(url)
        if (
            parts.scheme != "https"
            or parts.netloc not in ("prices.azure.com", "prices.azure.com:443")
            or parts.path != "/api/retail/prices"
        ):
            raise ValueError("unexpected Azure pagination URL")
        for attempt in range(4):
            if self.requests >= MAX_REQUESTS:
                raise ValueError("retail request limit exceeded")
            if self.requests:
                time.sleep(1.8)
            self.requests += 1
            delay = 3 * 2**attempt
            try:
                with self.opener.open(url, timeout=30) as response:
                    return json.load(response, parse_float=Decimal)
            except HTTPError as exc:
                if attempt == 3 or exc.code not in (408, 429, 500, 502, 503, 504):
                    raise
                delay = max(delay, int(exc.headers.get("Retry-After", "0")))
                if delay > 60:
                    raise
            except (OSError, HTTPException):
                if attempt == 3:
                    raise
            time.sleep(delay)

    def fetch(self, region, ids):
        meters = " or ".join(f"meterId eq '{meter}'" for meter in ids)
        query = f"priceType eq 'Consumption' and armRegionName eq '{region}' and ({meters})"
        url = (
            ENDPOINT
            + "?"
            + urlencode(
                {"api-version": "2023-01-01-preview", "currencyCode": "USD", "$filter": query}
            )
        )
        seen = set()
        while url:
            if not isinstance(url, str) or url in seen or len(seen) >= 4:
                raise ValueError("invalid or excessive retail pagination")
            seen.add(url)
            page = self.page(url)
            if (
                not isinstance(page, dict)
                or page.get("BillingCurrency") != "USD"
                or not isinstance(page.get("Items"), list)
            ):
                raise ValueError("invalid USD retail response")
            for row in page["Items"]:
                if (
                    not isinstance(row, dict)
                    or row.get("armRegionName") != region
                    or row.get("meterId") not in ids
                ):
                    raise ValueError("unexpected meter or region in retail response")
                yield normalize(row, live=True)
            url = page.get("NextPageLink")


def active(row, instant):
    return row["effectiveStartDate"] <= instant and (
        row["effectiveEndDate"] is None or instant < row["effectiveEndDate"]
    )


def finding(row, kind, detail):
    return {
        "kind": kind,
        **{key: row[key] for key in ("source", "line", *IDENTITY)},
        "tier": str(row["tierMinimumUnits"]),
        "detail": detail,
    }


def compare(bands, candidates):
    """Only compare one named schedule. Azure can share an ID and SKU across names."""
    base = bands[0]
    matching = [
        row
        for row in candidates
        if row["skuId"] == base["skuId"] and row["meterName"] == base["meterName"]
    ]
    if not matching:
        if candidates:
            names = sorted({f"{r['skuId']} {r['meterName']}" for r in candidates})
            yield finding(base, "reassigned", f"only these active SKU/meter pairs remain: {names}")
        else:
            yield finding(base, "missing", "no active regional meter")
        return
    # Mirror the estimator: never fill a newer partial revision with older active tiers.
    latest = max(r["effectiveStartDate"] for r in matching)
    current = defaultdict(list)
    for row in matching:
        if row["effectiveStartDate"] == latest:
            current[row["tierMinimumUnits"]].append(row)
    omitted = {r["tierMinimumUnits"] for r in matching} - current.keys()
    if omitted:
        tiers = ", ".join(map(str, sorted(omitted)))
        yield finding(base, "ambiguous", f"revision {latest} omits active tiers [{tiers}]")
        return
    if current.keys() != bands.keys():
        before = ", ".join(map(str, sorted(bands)))
        after = ", ".join(map(str, sorted(current)))
        yield finding(base, "tiers_changed", f"tier minima [{before}] -> [{after}]")
    for tier, pinned in bands.items():
        if tier not in current:
            continue
        rows = current[tier]
        live = rows[0]
        if any(r != live for r in rows):
            yield finding(pinned, "ambiguous", f"conflicting rates effective {latest}")
            continue
        # These Azure Cache SKUs also list older whole-cache meters. Regional
        # aliases for other products can legitimately use a shared meter ID.
        if (
            pinned["productName"] in {"Azure Redis Cache Standard", "Azure Redis Cache Premium"}
            and live.get("isPrimaryMeterRegion") is not True
        ):
            yield finding(pinned, "nonprimary", "verify the primary Redis Cache Instance meter")
        if live["unitPrice"] != pinned["unitPrice"] or live["retailPrice"] != pinned["unitPrice"]:
            yield finding(
                pinned,
                "price_changed",
                f"USD {pinned['unitPrice']} -> unit {live['unitPrice']}, "
                f"retail {live['retailPrice']}",
            )
        for key in ("unitOfMeasure", *METADATA, *DATES):
            if live[key] != pinned[key]:
                kind = {"unitOfMeasure": "units_changed", "productId": "reassigned"}.get(
                    key, "metadata_changed"
                )
                yield finding(pinned, kind, f"{key} {pinned[key]} -> {live[key]}")


def audit(report, instant, warn_days, client):
    schedules = load_schedules()
    findings = report["findings"]
    meters = defaultdict(set)
    counts = Counter()
    for bands in schedules:
        base = bands[0]
        counts[base["source"]] += len(bands)
        meters[base["armRegionName"]].add(base["meterId"])
        for row in bands.values():
            end = row["effectiveEndDate"]
            if row["effectiveStartDate"] > instant:
                findings.append(finding(row, "future", f"starts {row['effectiveStartDate']}"))
            elif end and end <= instant:
                findings.append(finding(row, "expired", f"ended {end}"))
            elif end and (end.date() - instant.date()).days <= warn_days:
                findings.append(finding(row, "expiring", f"ends {end}"))
    report.update(records=sum(counts.values()), schedules=len(schedules), sources=dict(counts))
    if client is None:
        return
    # Complete all pages before interpreting an absent rate as missing.
    by_meter = defaultdict(list)
    for region in sorted(meters):
        ids = sorted(meters[region])
        for start in range(0, len(ids), BATCH):
            for row in client.fetch(region, ids[start : start + BATCH]):
                if active(row, instant):
                    by_meter[region, row["meterId"]].append(row)
    for bands in schedules:
        base = bands[0]
        findings.extend(compare(bands, by_meter[base["armRegionName"], base["meterId"]]))


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true", help="only inspect local snapshots")
    parser.add_argument(
        "--as-of",
        type=date.fromisoformat,
        default=datetime.now(UTC).date(),
        metavar="YYYY-MM-DD",
        help="evaluate at midnight UTC (default today)",
    )
    parser.add_argument(
        "--warn-days", type=int, default=60, help="expiry warning window (default 60)"
    )
    parser.add_argument("--json", type=Path, metavar="PATH", help="write a JSON report")
    args = parser.parse_args(argv)
    if args.warn_days < 0:
        parser.error("--warn-days must be nonnegative")
    if args.json and args.json.resolve() in {ROOT / path for path in SOURCES}:
        parser.error("cannot overwrite a rate source")
    client = None if args.offline else RetailClient()
    report = {
        "mode": "offline" if args.offline else "live",
        "as_of": args.as_of.isoformat(),
        "warn_days": args.warn_days,
        "records": 0,
        "schedules": 0,
        "findings": [],
    }
    try:
        audit(
            report, datetime.combine(args.as_of, datetime.min.time(), UTC), args.warn_days, client
        )
    except (OSError, HTTPException, ValueError, InvalidOperation, csv.Error, OverflowError) as exc:
        report["error"] = str(exc)
    report["requests"] = client.requests if client else 0
    report["counts"] = dict(Counter(f["kind"] for f in report["findings"]))
    failed = any(kind != "expiring" for kind in report["counts"])
    code = 2 if "error" in report else int(failed)
    report["exit_code"] = code
    print(
        f"{report['mode']} {args.as_of} UTC | {report['records']} records | "
        f"{report['schedules']} schedules | {report['requests']} requests | {report['counts']}"
    )
    for f in report["findings"]:
        print(
            f"{f['kind']} {f['source']}:{f['line']} {f['armRegionName']} {f['meterName']} "
            f"{f['skuId']} tier {f['tier']} | {f['detail']}"
        )
    if "error" in report:
        print(f"Incomplete audit: {report['error']}")
    if args.json:
        try:
            args.json.parent.mkdir(parents=True, exist_ok=True)
            args.json.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        except OSError as exc:
            parser.error(str(exc))
    return code


if __name__ == "__main__":
    raise SystemExit(main())
