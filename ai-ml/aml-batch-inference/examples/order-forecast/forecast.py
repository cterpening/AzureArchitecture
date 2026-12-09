"""Train versioned store/SKU models and forecast the quantity of the next order."""
import argparse
import csv
import hashlib
import json
import math
import os
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor
from datetime import date
from pathlib import Path
from statistics import mean, median
from tempfile import NamedTemporaryFile


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode("utf-8")


def digest(value):
    return hashlib.sha256(canonical(value)).hexdigest()


def records(path, fields):
    with Path(path).open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream)
        if reader.fieldnames != fields:
            raise ValueError(f"Expected CSV fields {fields}, got {reader.fieldnames}")
        for line, row in enumerate(reader, 2):
            if None in row or any(not value or not value.strip() for value in row.values()):
                raise ValueError(f"Incomplete record at line {line}")
            yield {name: value.strip() for name, value in row.items()}


def quantity(value):
    q = int(value)
    if not 0 <= q <= 1_000_000_000:
        raise ValueError("Quantity must be between 0 and 1000000000.")
    return q


def observations(path):
    groups = defaultdict(dict)
    for row in records(path, ["store", "sku", "date", "quantity"]):
        key = (row["store"], row["sku"])
        day = date.fromisoformat(row["date"])
        if day in groups[key]:
            raise ValueError(f"Duplicate observation for {key} on {day}")
        groups[key][day] = quantity(row["quantity"])
    return groups


def coefficients(method, ys):
    if method == "last":
        return ys[-1], 0
    if method == "smoothed":
        level = ys[0]
        for y in ys[1:]:
            level = (level + y) / 2
        return level, 0
    if method != "trend":
        raise ValueError(f"Unknown forecast method {method}")
    xs = range(len(ys))
    center_x = mean(xs)
    center_y = mean(ys)
    variance = sum((x - center_x) ** 2 for x in xs)
    slope = sum((x - center_x) * (y - center_y) for x, y in zip(xs, ys)) / variance if variance else 0
    return center_y + slope * (xs[-1] - center_x), slope


def prediction(level, slope):
    return max(0, math.floor(level + slope + 0.5))


def fit_entity(item):
    (store, sku), ys = item
    methods = ("last", "smoothed", "trend")
    # Every validation prediction sees only observations preceding that order.
    errors = dict.fromkeys(methods, 0)
    for i in range(max(2, len(ys) - 8), len(ys)):
        past = ys[max(0, i - 8):i]
        for method in methods:
            errors[method] += abs(ys[i] - prediction(*coefficients(method, past)))
    method = min(methods, key=errors.get)
    level, slope = coefficients(method, ys[-8:])
    return {"store": store, "sku": sku, "method": method, "level": level, "slope": slope,
            "observations": len(ys)}


def fit(groups, cutoff, workers=1):
    if not 1 <= workers <= 32:
        raise ValueError("Use 1 to 32 local training workers.")
    history = {}
    by_sku = defaultdict(list)
    for key, points in sorted(groups.items()):
        ys = [q for day, q in sorted(points.items()) if day <= cutoff]
        if ys:
            history[key] = ys
            by_sku[key[1]].extend(ys)
    if not history:
        raise ValueError("Training requires an observation on or before the cutoff.")
    if workers == 1:
        entities = [fit_entity(pair) for pair in history.items()]
    else:
        with ProcessPoolExecutor(max_workers=min(workers, len(history))) as pool:
            entities = list(pool.map(fit_entity, history.items()))
    payload = {"format": 1, "cutoff": cutoff.isoformat(), "entities": entities,
               "sku_median": {k: median(v) for k, v in by_sku.items()},
               "global_median": median(q for values in by_sku.values() for q in values)}
    return {"version": digest(payload), "model": payload}


class Predictor:
    def __init__(self, bundle):
        model = bundle["model"]
        if model["format"] != 1 or digest(model) != bundle["version"]:
            raise ValueError("Unknown model format or model checksum mismatch.")
        self.version = bundle["version"]
        self.model = model
        self.entities = {(m["store"], m["sku"]): m for m in model["entities"]}

    def score(self, store, sku):
        if not all(isinstance(key, str) and key.strip() for key in (store, sku)):
            raise ValueError("A nonempty store and SKU are required.")
        model = self.entities.get((store, sku))
        if model:
            q, route = prediction(model["level"], model["slope"]), "entity"
        elif sku in self.model["sku_median"]:
            q, route = prediction(self.model["sku_median"][sku], 0), "sku_fallback"
        else:
            q, route = prediction(self.model["global_median"], 0), "global_fallback"
        return {"store": store, "sku": sku, "quantity": q, "route": route, "version": self.version}


def evaluate(groups, predictor, cutoff):
    errors, baseline_errors = [], []
    for (store, sku), points in sorted(groups.items()):
        earlier = sorted((day, q) for day, q in points.items() if day <= cutoff)
        later = sorted((day, q) for day, q in points.items() if day > cutoff)
        # Compare like for like: one known entity, one next order, one prediction.
        if earlier and later:
            actual = later[0][1]
            errors.append(abs(predictor.score(store, sku)["quantity"] - actual))
            baseline_errors.append(abs(earlier[-1][1] - actual))
    return {"pairs": len(errors), "mae": mean(errors) if errors else None,
            "last_order_mae": mean(baseline_errors) if errors else None}


def publish(path, payload):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(dir=path.parent, delete=False) as stream:
        tmp = Path(stream.name)
        try:
            stream.write(payload)
            stream.flush()
            os.fsync(stream.fileno())
        except BaseException:
            stream.close()
            tmp.unlink(missing_ok=True)
            raise
    try:
        # Atomic create; retries can reuse an identical artifact, including concurrent runs.
        try:
            os.link(tmp, path)
        except FileExistsError:
            if path.read_bytes() != payload:
                raise ValueError(f"Output already contains different bytes: {path}") from None
    finally:
        tmp.unlink(missing_ok=True)


def assets(bundle):
    """Model folders and immutable asset versions for one completed training run."""
    Predictor(bundle)
    for entity in bundle["model"]["entities"]:
        name = "order-" + digest([entity["store"], entity["sku"]])[:24]
        data = {"format": 1, "cutoff": bundle["model"]["cutoff"], "entity": entity}
        yield name, digest(data), "entities/" + name, data
    # Keep the routed model separate so it does not include every individual artifact twice.
    yield "order-family", bundle["version"], "family", bundle


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    train = commands.add_parser("train")
    train.add_argument("--orders", type=Path, required=True)
    train.add_argument("--cutoff", type=date.fromisoformat, required=True)
    train.add_argument("--workers", type=int, default=1)
    train.add_argument("--models", type=Path, required=True)
    train.add_argument("--evaluation", type=Path, required=True)
    score = commands.add_parser("score")
    score.add_argument("--models", type=Path, required=True)
    score.add_argument("--requests", type=Path, required=True)
    score.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    if args.action == "train":
        groups = observations(args.orders)
        bundle = fit(groups, args.cutoff, args.workers)
        evaluation = evaluate(groups, Predictor(bundle), args.cutoff)
        for _, _, folder, artifact in assets(bundle):
            publish(args.models / folder / "model.json", canonical(artifact))
        publish(args.evaluation / "metrics.json", canonical({"version": bundle["version"], **evaluation}))
    else:
        predictor = Predictor(json.loads((args.models / "model.json").read_bytes()))
        forecasts = [predictor.score(row["store"], row["sku"])
                     for row in records(args.requests, ["store", "sku"])]
        publish(args.out / "predictions.jsonl", b"".join(canonical(row) + b"\n" for row in forecasts))


if __name__ == "__main__":
    main()
