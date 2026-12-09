"""Discover changed AVM starters for CI and run the selected language checks."""

import argparse
import json
from pathlib import Path
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
HUB = Path("networking/hub-spoke-topology")
SHARED = {".github/workflows/hub-spoke-validation.yml", "scripts/avm_ci.py", "catalog/avm-workload-scopes.csv"}


def changed_files(base):
    if not base or not base.strip("0"):
        return None
    result = subprocess.run(["git", "diff", "--name-only", "-z", base, "HEAD"], cwd=ROOT, capture_output=True)
    if result.returncode:
        raise RuntimeError(f"Unable to compare the checkout with {base}: {result.stderr.decode(errors='replace')}")
    return {value.decode() for value in result.stdout.split(b"\0") if value}


def matrices(changes):
    everything = changes is None or any(p in SHARED or p.startswith("scripts/avm-bicep-batches/") for p in changes)
    touched = set() if everything else {ancestor for p in changes for ancestor in Path(p).parents}
    result = {}
    for language, entry, original in (("terraform", "AVM_Terraform/main.tf", HUB),
                                       ("bicep", "AVM_Bicep/main.bicep", HUB / "bicep")):
        listed = subprocess.check_output(
            ["git", "ls-files", "--cached", "--others", "--exclude-standard", "-z", "--", "*/" + entry], cwd=ROOT)
        roots = [Path(name.decode()).parent for name in listed.split(b"\0") if name and (ROOT / name.decode()).is_file()]
        paths = sorted(p.as_posix() for p in roots if everything or p.parent in touched)
        if everything or HUB in touched:
            paths.insert(0, original.as_posix())
        # Give each variant its own result until a full dispatch exceeds GitHub's matrix limit.
        size = max(1, (len(paths) + 255) // 256)
        result[language] = []
        for offset in range(0, len(paths), size):
            group = paths[offset:offset + size]
            label = group[0] if len(group) == 1 else f"{group[0]} +{len(group) - 1}"
            result[language].append({"label": label, "paths": group})
    return result


def check(language, paths, binary):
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
