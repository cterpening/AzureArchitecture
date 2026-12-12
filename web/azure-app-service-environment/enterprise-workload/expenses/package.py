"""Produce one portable release ZIP, including locked runtime dependencies, for both App Service sites."""
import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED

APP = Path(__file__).resolve().parent / "app"


def package(destination, npm):
    destination.mkdir(parents=True, exist_ok=True)
    target = destination / "expenses.zip"
    with tempfile.TemporaryDirectory() as t:
        work = Path(t)
        for name in ["server.cjs", "package.json", "package-lock.json"]:
            shutil.copy2(APP / name, work / name)
        subprocess.run([npm, "ci", "--ignore-scripts", "--omit=dev", "--no-audit", "--no-fund"], cwd=work, check=True)
        with ZipFile(target, "w", compression=ZIP_DEFLATED) as archive:
            for path in sorted(work.rglob("*")):
                relative = path.relative_to(work)
                if path.is_file() and ".bin" not in relative.parts:
                    archive.write(path, relative.as_posix())
    checksum = hashlib.sha256(target.read_bytes()).hexdigest()
    (destination / "expenses.sha256").write_text(checksum + "  expenses.zip\n", encoding="ascii")
    return checksum


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("destination", type=Path)
    parser.add_argument("--npm", default=shutil.which("npm.cmd") or shutil.which("npm") or "npm")
    args = parser.parse_args()
    print(package(args.destination, args.npm))
