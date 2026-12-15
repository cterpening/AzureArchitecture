"""Exact incremental USD quotes from the public snapshot, optionally verified with Azure."""

import csv
import re
from collections import defaultdict
from datetime import UTC, datetime, timedelta
from decimal import Context, Decimal, Inexact, localcontext
from http.client import HTTPException

import rate_watch

SNAPSHOT = "2026-12-13"
SOURCES = {
    "catalog/cost-rates.csv",
    "scripts/cost-estimates/optional-rates.csv",
    "scripts/cost-estimates/pilots/fixtures/retention-rates.csv",
}
_AS_OF = datetime.fromisoformat(SNAPSHOT).replace(tzinfo=UTC)
_CACHE_AGE = timedelta(minutes=5)


class RateError(ValueError):
    """No reliable quote is available for these inputs."""


def _amount(value, name):
    if type(value) in (int, Decimal) or (
        type(value) is str and re.fullmatch(r"[0-9]+(?:\.[0-9]+)?", value)
    ):
        amount = Decimal(value)
        if amount.is_finite() and amount >= 0:
            return amount or Decimal(0)
    raise RateError(f"Supply {name} as nonnegative decimal billing units.")


def _integrate(bands, quantity, prior):
    # Price only the intersection with [prior, prior + quantity). Never round a band.
    total, tiers = Decimal(0), []
    with localcontext(Context(prec=100)) as ctx:
        ctx.traps[Inexact] = True
        end = prior + quantity
        floors = sorted(bands)
        for floor, limit in zip(floors, [*floors[1:], end]):
            used = max(Decimal(0), min(limit, end) - max(floor, prior))
            price = bands[floor]["unitPrice"]
            cost = used * price
            total += cost
            tiers.append(
                {
                    "tierMinimumUnits": str(floor),
                    "unitPrice": str(price),
                    "quantity": str(used),
                    "usd": str(cost),
                }
            )
    return total, tiers


def _now():
    return datetime.now(UTC)


class RateBook:
    """Reuse one instance per quote. Live verification never falls back to offline prices."""

    def __init__(self, live=False):
        if type(live) is not bool:
            raise RateError("Select live verification with a boolean.")
        self._schedules = defaultdict(list)
        self._cache = {}
        try:
            for bands in rate_watch.load_schedules():
                row = bands[0]
                if row["source"] in SOURCES:
                    self._schedules[row["meterId"], row["armRegionName"]].append(bands)
        except (OSError, csv.Error, ArithmeticError, ValueError, KeyError, TypeError):
            raise RateError(
                "Check the local USD retail snapshot with rate_watch.py --offline."
            ) from None
        self._live = live
        self._client = None

    def _verify(self, bands):
        # Only trusted public identifiers from the local schedule enter the HTTP request.
        base = bands[0]
        key = base["armRegionName"], base["meterId"]
        now = _now()
        checked, rows = self._cache.get(key, (None, None))
        try:
            if checked is None or not timedelta(0) <= now - checked < _CACHE_AGE:
                if self._client is None:
                    self._client = rate_watch.RetailClient()
                rows = list(self._client.fetch(key[0], [key[1]]))
                if any((r["armRegionName"], r["meterId"]) != key for r in rows):
                    raise ValueError("Unexpected retail identity.")
                checked = now = _now()
            active = [r for r in rows if rate_watch.active(r, now)]
            change = next(rate_watch.compare(bands, active), None)
        except (OSError, HTTPException, ArithmeticError, ValueError, KeyError, TypeError):
            raise RateError(
                "Azure retail verification unavailable. Retry the live quote."
            ) from None
        if change:
            raise RateError(f"Azure retail check failed ({change['kind']}). Review the snapshot.")
        self._cache[key] = checked, rows
        return checked.isoformat()

    def price(self, meter_id, region, unit, quantity, prior=Decimal(0), *, sku_id=None):
        """Both quantities use meter units. One unit of a 1M meter means one million."""
        keys = (meter_id, region, unit) if sku_id is None else (meter_id, region, unit, sku_id)
        if any(type(k) is not str or not k.strip() for k in keys):
            raise RateError("Supply the exact retail meter ID, region, unit and optional SKU ID.")
        quantity = _amount(quantity, "quantity")
        prior = _amount(prior, "prior usage")
        matches = [
            bands
            for bands in self._schedules.get((meter_id, region), ())
            if bands[0]["unitOfMeasure"] == unit and (sku_id is None or bands[0]["skuId"] == sku_id)
        ]
        if not matches:
            raise RateError("No matching rate. Check the meter ID, region, billing unit and SKU.")
        if len(matches) != 1:
            raise RateError("Ambiguous retail schedule. Check the SKU ID and meter.")
        (bands,) = matches
        base = bands[0]
        if not base["skuId"].startswith(base["productId"] + "/") or any(
            not rate_watch.active(row, _AS_OF)
            or row["effectiveEndDate"] != base["effectiveEndDate"]
            or (row["unitPrice"] == 0 and (floor > 0 or len(bands) == 1))
            for floor, row in bands.items()
        ):
            raise RateError("Review the snapshot SKU, effective dates and paid tiers.")
        try:
            usd, tiers = _integrate(bands, quantity, prior)
        except ArithmeticError:
            raise RateError("Quantity or prior usage exceeds exact quote precision.") from None
        checked = self._verify(bands) if self._live else None
        return {
            **{
                k: base[k]
                for k in (*rate_watch.METADATA, "meterName", "meterId", "skuId", "source")
            },
            "region": region,
            "unit": unit,
            "quantity": str(quantity),
            "prior": str(prior),
            "usd": usd,
            "tiers": tiers,
            "snapshot": SNAPSHOT,
            **{k: base[k].isoformat() if base[k] else None for k in rate_watch.DATES},
            "liveVerified": checked is not None,
            "checkedAt": checked,
        }
