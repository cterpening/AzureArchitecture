"""Compare two stable customer snapshots exported with an explicit common journal watermark."""
import argparse
import csv
import hashlib
import json
from pathlib import Path


def snapshot(path):
    result = {}
    with path.open(newline="", encoding="utf-8-sig") as file:
        reader = csv.DictReader(file)
        if reader.fieldnames != ["CUSTOMER_ID","CREDIT_CENTS"]:
            raise ValueError("Expected CUSTOMER_ID,CREDIT_CENTS")
        for row in reader:
            key = row["CUSTOMER_ID"]
            if not key or key in result or None in row:
                raise ValueError("Invalid or duplicate customer in " + path.name)
            value = int(row["CREDIT_CENTS"])
            if value < 0:
                raise ValueError("Negative credit in " + path.name)
            result[key] = value
    return result


def reconcile(source, target, source_mark, target_mark):
    left, right = snapshot(source), snapshot(target)
    different = sorted(key for key in left.keys() & right.keys() if left[key] != right[key])
    return {"sourceWatermark":source_mark, "targetWatermark":target_mark,
            "matched":source_mark == target_mark and source_mark >= 0 and left == right,
            "sourceRows":len(left),"targetRows":len(right),"sourceCreditCents":sum(left.values()),
            "targetCreditCents":sum(right.values()),"missing":sorted(left.keys()-right.keys()),
            "extra":sorted(right.keys()-left.keys()),"different":different,
            "sourceSha256":hashlib.sha256(source.read_bytes()).hexdigest(),
            "targetSha256":hashlib.sha256(target.read_bytes()).hexdigest()}


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source",type=Path)
    cli.add_argument("target",type=Path)
    cli.add_argument("source_watermark",type=int)
    cli.add_argument("target_watermark",type=int)
    args = cli.parse_args()
    result = reconcile(args.source,args.target,args.source_watermark,args.target_watermark)
    print(json.dumps(result,indent=2))
    raise SystemExit(not result["matched"])
