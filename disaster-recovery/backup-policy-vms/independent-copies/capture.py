"""Create one complete archive on a regional VM's protected data disk. Requires PostgreSQL client tools."""

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from uuid import uuid4


def sync_directory(directory):
    fd = os.open(directory, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def capture(disk):
    disk = Path(disk).resolve(strict=True)
    started = datetime.now(timezone.utc)
    work = Path(tempfile.mkdtemp(prefix=".incomplete-", dir=disk))
    try:
        dump = work / "database.dump"
        subprocess.run(
            [
                "pg_dump",
                "--format=custom",
                "--no-owner",
                "--no-privileges",
                "--file",
                str(dump),
            ],
            check=True,
        )
        subprocess.run(
            ["pg_restore", "--list", str(dump)], stdout=subprocess.DEVNULL, check=True
        )
        with dump.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
            os.fsync(stream.fileno())
        receipt = {
            "startedUtc": started.isoformat(),
            "completedUtc": datetime.now(timezone.utc).isoformat(),
            "sha256": digest,
            "bytes": dump.stat().st_size,
        }
        with (work / "receipt.json").open("w", encoding="utf-8") as stream:
            json.dump(receipt, stream)
            stream.flush()
            os.fsync(stream.fileno())
        sync_directory(work)
        target = disk / (started.strftime("%Y%m%dT%H%M%SZ-") + uuid4().hex)
        work.rename(target)
        sync_directory(disk)
        return target
    finally:
        if work.exists():
            shutil.rmtree(work)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "disk",
        type=Path,
        help="Mounted, protected Linux data disk. Connection settings come from libpq.",
    )
    print(capture(parser.parse_args().disk))
