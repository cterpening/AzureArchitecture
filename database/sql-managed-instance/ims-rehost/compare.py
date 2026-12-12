"""Compare IMSPILOT's source and target call traces from their job outputs."""
import argparse
from pathlib import Path
import re

LINE = re.compile(r"RCIMS\|([A-Z0-9-]+)\|([A-Z0-9]{2})\|([-A-Z0-9:.]+)\s*$")


def events(text):
    result = []
    for line in text.splitlines():
        if "RCIMS|" in line:
            match = LINE.search(line)
            if not match:
                raise ValueError("Malformed IMS probe output.")
            result.append(match.groups())
    if not result or result[-1] != ("MISSING-ROOT", "GE", "-"):
        raise ValueError("Incomplete call trace.")
    return result


def compare(source, target):
    left, right = events(source), events(target)
    if len(left) != len(right):
        raise ValueError("IMS call counts differ.")
    for number, (a, b) in enumerate(zip(left, right), 1):
        if a != b:
            raise ValueError(f"Call {number} differs: {a!r} versus {b!r}")
    return len(left)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source_job", type=Path)
    parser.add_argument("target_job", type=Path)
    args = parser.parse_args()
    print(f"{compare(args.source_job.read_text(), args.target_job.read_text())} IMS calls matched.")
