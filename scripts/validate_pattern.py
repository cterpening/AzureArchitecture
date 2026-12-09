"""Validate starter infrastructure using only temporary provider and build outputs."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def starter_dirs(repo):
    tracked = subprocess.check_output(["git", "ls-files", "-z"], cwd=repo)
    dirs = set()
    for filename in os.fsdecode(tracked).split("\0"):
        path = Path(filename)
        if not filename or path.parts[0].startswith(("_", ".")):
            continue
        if path.name == "main.tf":
            directory = path.parent
            dirs.add(repo / (directory.parent if directory.name == "terraform" else directory))
        elif path.name == "main.bicep" and path.parent.name == "bicep":
            dirs.add(repo / path.parent.parent)
    return sorted(dirs)


def check(command, directory, env):
    print(f"  {subprocess.list2cmdline([str(arg) for arg in command])}", flush=True)
    try:
        return subprocess.run(command, cwd=directory, env=env).returncode == 0
    except OSError as error:
        print(error, file=sys.stderr)
        return False


def validate(directory, fix_fmt):
    module = directory / "terraform" if (directory / "terraform/main.tf").is_file() else directory
    terraform = (module / "main.tf").is_file()
    template = directory / "bicep" / "main.bicep"
    if not terraform and not template.is_file():
        print(f"No starter entry point in {directory}", file=sys.stderr)
        return False
    results = []
    with tempfile.TemporaryDirectory(prefix="architecture-validation-") as scratch:
        # Use the caller's existing dependency lock if present, without editing it.
        env = dict(os.environ, TF_DATA_DIR=str(Path(scratch) / "terraform"))
        if terraform:
            fmt = ["terraform", "fmt", "-recursive"]
            results.append(check(fmt if fix_fmt else fmt + ["-check"], module, env))
            initialized = check(["terraform", "init", "-backend=false", "-input=false",
                                 "-lockfile=readonly"], module, env)
            results.append(initialized)
            if initialized:
                results.append(check(["terraform", "validate"], module, env))
        if template.is_file():
            compiler = [shutil.which("bicep"), "build"] if shutil.which("bicep") else ["az", "bicep", "build", "--file"]
            modules = sorted((template.parent / "modules").glob("*.bicep"))
            for source in [template, *modules]:
                results.append(check([*compiler, source, "--outfile", Path(scratch) / "template.json"], directory, env))
    return all(results)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("pattern", nargs="?", type=Path)
    group.add_argument("--all", action="store_true")
    parser.add_argument("--fix-fmt", action="store_true")
    args = parser.parse_args()
    directories = starter_dirs(ROOT) if args.all else [(args.pattern or Path.cwd()).resolve()]
    if not directories:
        parser.error("no tracked starter entry points found")
    failures = []
    for directory in directories:
        print(f"Validating {directory}", flush=True)
        if not validate(directory, args.fix_fmt):
            failures.append(directory)
    for directory in failures:
        print(f"FAILED {directory}", file=sys.stderr)
    print(f"{len(directories) - len(failures)} passed, {len(failures)} failed.")
    return bool(failures)


if __name__ == "__main__":
    sys.exit(main())
