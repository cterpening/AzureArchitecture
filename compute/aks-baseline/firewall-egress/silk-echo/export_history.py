"""Read a bounded, versioned historical feature file from an authorized OneLake lakehouse."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
from urllib.parse import quote
from uuid import UUID

import requests


def export(workspace, lakehouse, file, target):
    parts = file.split("/")
    if any(not p or p in (".", "..") for p in parts):
        raise ValueError("Use a file path relative to the lakehouse Files folder.")
    url = f"https://onelake.dfs.fabric.microsoft.com/{workspace}/{lakehouse}/Files/" + "/".join(quote(p, safe="") for p in parts)
    token = subprocess.run([shutil.which("az") or "az", "account", "get-access-token", "--resource", "https://storage.azure.com/",
                            "--query", "accessToken", "-o", "tsv"], capture_output=True, text=True, check=True).stdout.strip()
    with requests.get(url, headers={"Authorization": "Bearer " + token}, timeout=30, allow_redirects=False, stream=True) as response:
        if response.status_code != 200:
            raise RuntimeError(f"OneLake returned HTTP {response.status_code}.")
        data = response.raw.read(1024 * 1024 + 1, decode_content=True)
    if len(data) > 1024 * 1024:
        raise ValueError("Use a pilot history window below 1 MiB.")
    history = json.loads(data)
    if not history["version"] or not history["dailyUnits"]:
        raise ValueError("The export needs a historical feature version and daily demand by SKU.")
    with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as temp:
        temp.write(data)
        tmp = Path(temp.name)
    tmp.replace(target)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--workspace", type=UUID, required=True)
    cli.add_argument("--lakehouse", type=UUID, required=True)
    cli.add_argument("--file", required=True)
    cli.add_argument("--output", type=Path, required=True)
    args = cli.parse_args()
    export(args.workspace, args.lakehouse, args.file, args.output)
