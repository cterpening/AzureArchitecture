"""Compare service-only USD charges for three messaging starters, offline. See MESSAGING.md."""

import argparse
import json
from decimal import Decimal as D
from pathlib import Path

import independent_prices as prices
import inventory

RATES = Path(__file__).with_name("optional-rates.csv")
SNAPSHOT = "2026-12-13"
PUBSUB = "web/azure-web-pubsub"
HUBS = "integration/azure-notification-hubs"
IOT = "industry/iot-central"
UNITS = (1, 2, 5, 10, 20, 50, 100)
MILLION = 1_000_000


def _check_source(case, expected):
    """Require the reviewed number, region, configuration and parent link for each resource."""
    folder = case + "/terraform"
    files = inventory.parse(folder)
    resources, gaps, regions, _ = inventory.extract(case, folder, files)
    if gaps or regions != ["eastus2"]:
        raise ValueError(f"Review region and unresolved resources in {folder}")
    for address, fields in expected.items():
        kind, name = address.split(".")
        matches = [r for r in resources if r["type"] == kind]
        if (
            len(matches) != 1
            or matches[0]["count"] != 1
            or matches[0]["address"] != address
            or matches[0]["region"] != "eastus2"
        ):
            raise ValueError(f"Review {address} count or region in {folder}")
        resource = matches[0]
        (raw,) = [
            block[kind][name]
            for block in files[resource["file"]]["resource"]
            if name in block.get(kind, {})
        ]
        for key, value in fields.items():
            attrs = raw if key in {"web_pubsub_id", "namespace_name"} else resource["attrs"]
            if attrs.get(key) != value:
                raise ValueError(f"Review {address}.{key} in {folder}")


def _count(value, name):
    # Keep fractional meter calculations exact under the default Decimal precision.
    if type(value) is not int or value < 0 or value > 10**18:
        raise ValueError(f"{name} must be a nonnegative integer up to 10^18")


def _charge(catalog, service, sku, meter, unit, quantity, bands=(0,)):
    region = "Global" if service == "IoT Central" else "eastus2"
    rows = [
        row
        for row in catalog.rates[region, meter, unit]
        if row["serviceName"] == row["productName"] == service
        and row["skuName"] == sku
        and row["effectiveStartDate"][:10] <= SNAPSHOT < (row["effectiveEndDate"] or "9999")[:10]
    ]
    rates = {r["tierMinimumUnits"]: r["unitPrice"] for r in rows}
    if (
        len({(r["meterId"], r["skuId"], r["productId"]) for r in rows}) != 1
        or len(rows) != len(rates)
        or tuple(sorted(rates)) != bands
        or (len(bands) > 1 and rates[0] != 0)
        or any(rates[k] <= 0 for k in (bands[1:] or bands))
    ):
        raise ValueError(f"Check {service} {meter} {unit} schedule in {region}")
    split = prices.split_bands(D(quantity) / {"1M": MILLION, "1K": 1000}.get(unit, 1), rates)
    return prices.Charge(region, meter, unit, split, rows[0]["meterId"])


def _plan(*charges, reason=None, **counts):
    if reason:
        return dict(usd=None, reason=reason, **counts)
    return dict(
        usd=sum((c.monthly for c in charges), D(0)),
        meters=[
            {
                "name": c.meter,
                "id": c.meter_id,
                "region": c.region,
                "unit": c.unit,
                "quantityAndUSDPerUnit": c.bands,
                "usd": c.monthly,
            }
            for c in charges
        ],
        **counts,
    )


def _report(case, default, scope, **inputs):
    return dict(
        source=case + "/terraform",
        region="eastus2",
        default=default,
        snapshot=SNAPSHOT,
        scope=scope + ". Service only. Excludes logs, data transfer and other services.",
        **inputs,
        plans={},
    )


def pubsub(days, units=1):
    """Supply one (peak concurrent connections, billable outbound messages) pair per full day."""
    if type(units) is not int or units not in UNITS:
        raise ValueError(f"Choose a Standard unit count from {UNITS}")
    if not isinstance(days, (list, tuple)) or not days:
        raise ValueError("Supply at least one full day")
    for day in days:
        if not isinstance(day, (list, tuple)) or len(day) != 2:
            raise ValueError("Supply a connections and messages pair per day")
        _count(day[0], "Connections")
        _count(day[1], "Messages")
    _check_source(
        PUBSUB,
        {
            "azurerm_web_pubsub.main": {"sku": "Free_F1", "capacity": 1},
            "azurerm_web_pubsub_hub.default": {"web_pubsub_id": "${azurerm_web_pubsub.main.id}"},
        },
    )
    peak = max(c for c, _ in days)
    excess = [max(0, m - MILLION * units) for _, m in days]
    report = _report(
        PUBSUB,
        "Free_F1",
        "One instance at constant capacity for the supplied full days",
        days=len(days),
        peakConnections=peak,
        outboundMessages=sum(m for _, m in days),
    )
    plans = report["plans"]
    exceeded = sum(c > 20 or m > 20_000 for c, m in days)
    plans["Free_F1"] = _plan(
        reason="Free daily connection or message limit exceeded" if exceeded else None,
        units=1,
        maxConnections=20,
        includedPerDay=20_000,
        daysOverLimit=exceeded,
    )
    catalog = prices.Catalog(supplemental=RATES)
    plans["Standard_S1"] = _plan(
        _charge(catalog, "Web PubSub", "Standard", "Standard Unit", "1/Day", units * len(days)),
        _charge(catalog, "Web PubSub", "Standard", "Standard Message", "1M", sum(excess)),
        reason="Standard connection limit exceeded" if peak > units * 1000 else None,
        units=units,
        maxConnections=units * 1000,
        includedPerDay=MILLION * units,
        overageMessages=sum(excess),
        daysWithOverage=sum(n > 0 for n in excess),
    )
    return report


def notifications(devices, pushes):
    """Compare a single full-month namespace with no other usage of its tier in the subscription."""
    _count(devices, "Active devices")
    _count(pushes, "Pushes")
    _check_source(
        HUBS,
        {
            "azurerm_notification_hub_namespace.main": {
                "namespace_type": "NotificationHub",
                "sku_name": "Free",
            },
            "azurerm_notification_hub.main": {
                "namespace_name": "${azurerm_notification_hub_namespace.main.name}"
            },
        },
    )
    report = _report(
        HUBS,
        "Free",
        "One full-month namespace, no other same-tier subscription use",
        activeDevices=devices,
        pushes=pushes,
    )
    catalog = prices.Catalog(supplemental=RATES)
    for sku, limit in (("Free", 500), ("Basic", 200_000), ("Standard", 10_000_000)):
        charges = []
        reason = "Active device limit exceeded" if devices > limit else None
        if sku == "Free":
            if pushes > MILLION:
                reason = "Free monthly push limit exceeded"
        else:
            charges = [
                _charge(catalog, "Notification Hubs", sku, sku + " Unit", "1/Month", 1),
                _charge(
                    catalog,
                    "Notification Hubs",
                    sku,
                    sku + " Pushes",
                    "1M",
                    pushes,
                    (0, 10) if sku == "Basic" else (0, 10, 100),
                ),
            ]
        report["plans"][sku] = _plan(
            *charges,
            reason=reason,
            maxDevices=limit,
            includedPushes=MILLION if sku == "Free" else 10 * MILLION,
        )
    return report


def iot(devices, messages):
    """Compare one existing application with a constant fleet and fully earned pooled grants."""
    _count(devices, "Devices")
    _count(messages, "Messages")
    if devices > 200_000 or (devices == 0 and messages):
        raise ValueError("Use up to 200,000 active devices and no messages with an empty fleet")
    _check_source(IOT, {"azurerm_iotcentral_application.main": {"sku": "ST1"}})
    report = _report(
        IOT,
        "ST1",
        "Existing app. Constant hourly peak over 730 hours. Grants earned before use",
        activeDevices=devices,
        messages=messages,
        billedDeviceHours=max(0, devices - 2) * 730,
    )
    catalog = prices.Catalog(supplemental=RATES)
    for tier, allocation in enumerate((400, 5000, 30_000)):
        sku = f"ST{tier}"
        included = devices * allocation
        overage = max(0, messages - included)
        device = _charge(
            catalog,
            "IoT Central",
            "Standard",
            f"Standard Tier {tier}",
            "1/Hour",
            report["billedDeviceHours"],
        )
        meter = "Standard Overage Messages" + (" ST0" if tier == 0 else "")
        usage = _charge(catalog, "IoT Central", "Standard", meter, "1K", overage)
        if devices == 1 and overage:
            # The pricing page lists both per-device accrual and an allowance for two free devices.
            lower = _charge(
                catalog, "IoT Central", "Standard", meter, "1K", max(0, messages - 2 * allocation)
            )
            plan = _plan(
                reason="Verify earned credits for one device",
                includedRange=(allocation, 2 * allocation),
                usdRange=(lower.monthly, usage.monthly),
            )
        else:
            plan = _plan(device, usage, includedMessages=included, overageMessages=overage)
        report["plans"][sku] = plan
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="service", required=True)
    web = sub.add_parser("pubsub")
    web.add_argument(
        "--day", nargs=2, action="append", type=int, required=True, metavar=("PEAK", "MESSAGES")
    )
    web.add_argument("--units", type=int, choices=UNITS, default=1, help="Standard units only")
    web.add_argument(
        "--repeat", type=int, default=1, help="Repeat this daily pattern up to 366 times"
    )
    for command, count in (("notifications", "pushes"), ("iot", "messages")):
        cmd = sub.add_parser(command)
        cmd.add_argument("--devices", required=True, type=int)
        cmd.add_argument("--" + count, required=True, type=int)
    args = parser.parse_args()
    try:
        if args.service == "pubsub":
            if not 1 <= args.repeat <= 366:
                parser.error("--repeat must be 1 to 366")
            result = pubsub(args.day * args.repeat, args.units)
        elif args.service == "notifications":
            result = notifications(args.devices, args.pushes)
        else:
            result = iot(args.devices, args.messages)
    except ValueError as error:
        parser.error(str(error))
    print(json.dumps(result, default=str, indent=2))


if __name__ == "__main__":
    main()
