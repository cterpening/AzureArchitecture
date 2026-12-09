"""Discover changed AVM starters for CI and run the selected language checks."""

import argparse
from collections import defaultdict
import json
import operator
from pathlib import Path
import re
import runpy
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
HUB = Path("networking/hub-spoke-topology")
TERRAFORM_PINS = ("1.13.5", "1.17.3")
WORKLOAD_CHECKER = ROOT / "scripts/check-avm-workload-plans.py"
SHARED = {".github/workflows/hub-spoke-validation.yml", "scripts/avm_ci.py", "scripts/avm_terraform_plans.py",
          "scripts/check-avm-workload-plans.py",
          "catalog/avm-workload-scopes.csv", "catalog/avm-source-snapshot.json"}


def changed_files(base):
    if not base or not base.strip("0"):
        return None
    result = subprocess.run(["git", "diff", "--name-only", "-z", base, "HEAD"], cwd=ROOT, capture_output=True)
    if result.returncode:
        raise RuntimeError(f"Unable to compare the checkout with {base}: {result.stderr.decode(errors='replace')}")
    return {value.decode() for value in result.stdout.split(b"\0") if value}


def terraform_version(root):
    constraints = []
    operators = {">=": operator.ge, "<=": operator.le, "=": operator.eq, "!=": operator.ne,
                 "<": operator.lt, ">": operator.gt}
    for path in root.glob("*.tf"):
        for expression in re.findall(r'^\s*required_version\s*=\s*"([^"]+)"', path.read_text(encoding="utf-8-sig"), re.M):
            for part in expression.split(","):
                match = re.fullmatch(r"\s*(>=|<=|!=|=|>|<|~>)?\s*(\d+(?:\.\d+){0,2})\s*", part)
                if not match:
                    raise ValueError(f"Unsupported Terraform version constraint in {path}: {part}")
                op, number = match.groups()
                pieces = [int(n) for n in number.split(".")]
                version = tuple((pieces + [0, 0])[:3])
                if op == "~>":
                    constraints.append((operator.ge, version))
                    boundary = max(0, len(pieces) - 2)
                    upper = pieces[:boundary] + [pieces[boundary] + 1] + [0, 0]
                    constraints.append((operator.lt, tuple(upper[:3])))
                else:
                    constraints.append((operators[op or "="], version))
    for pin in TERRAFORM_PINS:
        if all(compare(tuple(map(int, pin.split("."))), version) for compare, version in constraints):
            return pin
    raise ValueError(f"No pinned Terraform CLI satisfies the constraints in {root}")


def matrix_groups(paths, language):
    versions = defaultdict(list)
    for path in paths:
        pin = terraform_version(ROOT / path) if language == "terraform" else None
        versions[pin].append(path)
    size = 1
    while sum((len(group) + size - 1) // size for group in versions.values()) > 256:
        size += 1
    entries = []
    for pin, group in versions.items():
        for offset in range(0, len(group), size):
            shard = group[offset:offset + size]
            label = shard[0] if len(shard) == 1 else f"{shard[0]} +{len(shard) - 1}"
            entry = {"label": label, "paths": shard}
            if pin:
                entry["terraform_version"] = pin
            entries.append(entry)
    return entries


def matrices(changes):
    everything = changes is None or any(p in SHARED or p.startswith("scripts/avm-bicep-batches/") for p in changes)
    touched = set() if everything else {ancestor for p in changes for ancestor in Path(p).parents}
    result = {}
    for language, entry, original in (("terraform", "AVM_Terraform/main.tf", HUB / "terraform"),
                                       ("bicep", "AVM_Bicep/main.bicep", HUB / "bicep")):
        listed = subprocess.check_output(
            ["git", "ls-files", "--cached", "--others", "--exclude-standard", "-z", "--", "*/" + entry], cwd=ROOT)
        roots = [Path(name.decode()).parent for name in listed.split(b"\0") if name and (ROOT / name.decode()).is_file()]
        paths = sorted(p.as_posix() for p in roots if everything or p.parent in touched)
        if everything or HUB in touched:
            paths.insert(0, original.as_posix())
        result[language] = matrix_groups(paths, language)
    return result


def check(language, paths, binary):
    checked_roots = runpy.run_path(str(WORKLOAD_CHECKER))["CHECKED_ROOTS"] if language == "terraform" else set()
    for name in paths:
        path = ROOT / name
        print(f"::group::{language} {name}", flush=True)
        if language == "terraform":
            if not list((path / "tests").glob("*.tftest.*")):
                raise RuntimeError(f"Missing Terraform test suite for {name}")
            for args in (["fmt", "-check", ".", "tests"], ["init", "-backend=false", "-input=false"], ["validate", "-no-color"]):
                subprocess.run([binary, *args], cwd=path, check=True)
            inspector = path / "tests/check_plans.py"
            if inspector.is_file():
                subprocess.run([sys.executable, str(inspector), "--terraform", binary], cwd=path, check=True)
            elif (path / "tests/expected-plans.json").is_file():
                subprocess.run([sys.executable, str(ROOT / "scripts/avm_terraform_plans.py"), str(path),
                                "--terraform", binary], cwd=ROOT, check=True)
            elif name in checked_roots:
                with tempfile.TemporaryFile() as plan_stream:
                    subprocess.run([binary, "test", "-json", "-verbose"], cwd=path, stdout=plan_stream, check=True)
                    plan_stream.seek(0)
                    subprocess.run([sys.executable, str(WORKLOAD_CHECKER)], cwd=path, stdin=plan_stream, check=True)
            else:
                subprocess.run([binary, "test", "-no-color"], cwd=path, check=True)
        else:
            subprocess.run([binary, "restore", "main.bicep"], cwd=path, check=True)
            suite = path / "tests/validate.py"
            command = [sys.executable, str(suite)] if suite.is_file() else [
                sys.executable, str(ROOT / "scripts/avm-bicep-batches/check.py"), str(path)]
            subprocess.run([*command, "--bicep", binary], cwd=path, check=True)
        print("::endgroup::", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    discover = commands.add_parser("discover")
    discover.add_argument("--base", default="")
    runner = commands.add_parser("check")
    runner.add_argument("language", choices=["bicep", "terraform"])
    runner.add_argument("paths", help="JSON array of variant directories")
    runner.add_argument("--binary", required=True)
    args = parser.parse_args()
    if args.command == "discover":
        for language, group in matrices(changed_files(args.base)).items():
            print(f"{language}={json.dumps(group, separators=(',', ':'))}")
    else:
        check(args.language, json.loads(args.paths), args.binary)


if __name__ == "__main__":
    main()
