"""Build a fresh Salt file root from immutable SUSE Git trees and reviewed local states."""
import argparse
from hashlib import sha256
import io
import json
from pathlib import Path
import shutil
import subprocess
import tarfile
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent


def bundle_digest(directory):
    hashes = {}
    for path in sorted(directory.rglob("*")):
        if path.is_symlink():
            raise ValueError("Unexpected symlink in the reviewed bundle.")
        if path.is_file():
            hashes[path.relative_to(directory).as_posix()] = sha256(path.read_bytes()).hexdigest()
    return sha256(json.dumps(hashes, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def export_formulas(repositories, target):
    lock = json.loads((ROOT/"formulas.lock.json").read_text())
    for entry in lock.values():
        repo = repositories / entry["repository"]
        commit, tree = entry["commit"], entry["tree"]
        if not repo.is_dir():
            raise ValueError("Missing local pinned formula repository: " + entry["repository"])
        found = subprocess.check_output(["git","-C",str(repo),"rev-parse","--verify",commit+"^{commit}"],text=True).strip()
        if found != commit:
            raise ValueError("Pinned SUSE commit is unavailable.")
        blob = subprocess.check_output(["git","-C",str(repo),"archive","--format=tar",commit,tree])
        with tarfile.open(fileobj=io.BytesIO(blob)) as files:
            for member in files.getmembers():
                parts = Path(member.name).parts
                if entry.get("extensions"):
                    if len(parts) != 3 or parts[1] not in ("modules", "states") or not parts[2].endswith("mod.py"):
                        continue
                    dest = target / ("_" + parts[1]) / parts[2]
                    dest.parent.mkdir(exist_ok=True)
                else:
                    dest = target / member.name
                if not dest.resolve().is_relative_to(target.resolve()) or not (member.isfile() or member.isdir()):
                    raise ValueError("Unexpected item in the formula tree.")
                if member.isdir():
                    dest.mkdir(parents=True, exist_ok=True)
                else:
                    with files.extractfile(member) as stream, dest.open("xb") as out:
                        shutil.copyfileobj(stream, out)


def bundle(inventory, repositories, destination):
    if destination.exists():
        raise FileExistsError("Select a new output directory for this generation.")
    with TemporaryDirectory(dir=destination.parent) as temp:
        stage = Path(temp)/"generation"
        states = stage/"states"
        states.mkdir(parents=True)
        export_formulas(repositories, states)
        shutil.copytree(ROOT/"states"/"sap_pilot", states/"sap_pilot")
        shutil.copy(ROOT/"formulas.lock.json",stage/"formulas.lock.json")
        (stage/"inventory.json").write_text(json.dumps(inventory,sort_keys=True,indent=2))
        stage.rename(destination)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("inventory","repositories","destination"):
        parser.add_argument(name,type=Path)
    args = parser.parse_args()
    bundle(json.loads(args.inventory.read_text()), args.repositories, args.destination)
    print(bundle_digest(args.destination))
