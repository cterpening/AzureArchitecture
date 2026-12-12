"""Compare Slurm job-array heat-conduction profiles with a serial finite-difference solution."""

import argparse
import json
import os
from pathlib import Path
import socket


def simulate(left, right):
    # Explicit finite differences on a 33-cell rod with fixed boundaries. Temperature is in millidegrees.
    profile = [left] + [20000] * 31 + [right]
    for _ in range(100):
        profile = (
            [left]
            + [
                (a + 2 * b + c) // 4
                for a, b, c in zip(profile, profile[1:], profile[2:])
            ]
            + [right]
        )
    return profile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["task", "compare"])
    parser.add_argument("directory", type=Path)
    args = parser.parse_args()
    cases = [
        (cold, warm)
        for cold in [5000, 10000, 15000]
        for warm in [35000, 45000, 55000, 65000]
    ]
    if args.mode == "task":
        rank, count = int(os.environ["SLURM_PROCID"]), int(os.environ["SLURM_NTASKS"])
        rows = [
            {"case": i, "profile": simulate(*cases[i])}
            for i in range(rank, len(cases), count)
        ]
        file = args.directory / f"rank-{rank}.json"
        pending = file.with_suffix(".tmp")
        pending.write_text(
            json.dumps({"host": socket.gethostname(), "ranks": count, "rows": rows})
        )
        pending.replace(file)
        return
    ranks = [
        json.loads(p.read_text()) for p in sorted(args.directory.glob("rank-*.json"))
    ]
    if (
        len(ranks) < 2
        or len({r["host"] for r in ranks}) != len(ranks)
        or any(r["ranks"] != len(ranks) for r in ranks)
    ):
        raise ValueError("Expected one complete rank per distinct node")
    rows = sorted((row for r in ranks for row in r["rows"]), key=lambda x: x["case"])
    expected = [{"case": i, "profile": simulate(*case)} for i, case in enumerate(cases)]
    if rows != expected:
        raise ValueError("Parallel profiles differ from the serial reference")
    print(
        f"{len(ranks)} nodes, {len(rows)} profiles and {sum(len(row['profile']) for row in rows)} temperatures agree with the serial result."
    )


if __name__ == "__main__":
    main()
