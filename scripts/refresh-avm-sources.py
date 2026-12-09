"""Refresh the published AVM inventory and the AzureRM-to-ARM evidence used by assess-avm.py."""
import argparse
import csv
from concurrent.futures import ThreadPoolExecutor
import hashlib
import io
import json
from pathlib import Path
import re
import subprocess
import time
from urllib.error import HTTPError
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parents[1]
INDEX = "a8715aa71bb9f0660a8d33d6b1cf0fc9468a2549"
AZURERM = "9577498891d9e17e261a01dd3fc199c470a44148"  # v4.58.0
AZURERM3 = "42a67742eb980e14eeab4ca0ed98d5c38c0fe414"  # v3.117.1


def fetch(url):
    for attempt in range(3):
        try:
            with urlopen(Request(url, headers={"User-Agent": "AzureArchitecture-catalog-review"}), timeout=40) as response:
                return response.read()
        except HTTPError as error:
            if error.code == 404:
                return None
            if error.code not in (429, 500, 502, 503, 504) or attempt == 2:
                raise
        except OSError:
            if attempt == 2:
                raise
        time.sleep(2 ** attempt)


def registry_record(item):
    language, kind, row = item
    name = row["ModuleName"]
    if language == "Terraform":
        project = row["RepoURL"].rstrip("/").split("/")[-1]
        match = re.fullmatch(r"terraform-([a-z0-9]+)-(.+)", project)
        if not match or name != match[2]:
            raise ValueError(f"Unexpected registry repository for {name}: {project}")
        source = f"Azure/{name}/{match[1]}"
        url = f"https://registry.terraform.io/v1/modules/{source}/versions"
    else:
        source = f"br/public:{name}"
        url = f"https://mcr.microsoft.com/v2/bicep/{name}/tags/list"
    response = fetch(url)
    versions = []
    if response:
        document = json.loads(response)
        versions = (document["tags"] if language == "Bicep"
                    else [version["version"] for entry in document["modules"] for version in entry["versions"]])
    releases = [v for v in versions if re.fullmatch(r"\d+\.\d+\.\d+", v)]
    return dict(language=language, kind=kind, name=name,
                arm=(f'{row["ProviderNamespace"]}/{row["ResourceType"]}' if kind == "resource" else None),
                status=row["ModuleStatus"], source=source,
                release=max(releases, key=lambda v: tuple(map(int, v.split(".")))) if releases else None)


def import_mapping(resource):
    short = resource.removeprefix("azurerm_")
    commit = AZURERM
    doc = f"website/docs/r/{short}.html.markdown"
    raw = fetch(f"https://raw.githubusercontent.com/hashicorp/terraform-provider-azurerm/{commit}/{doc}")
    if not raw:
        commit = AZURERM3
        raw = fetch(f"https://raw.githubusercontent.com/hashicorp/terraform-provider-azurerm/{commit}/{doc}")
    if not raw:
        return resource, None, None
    types = set()
    for line in raw.decode("utf-8-sig").splitlines():
        if not re.search(rf"^\s*terraform import\s+{re.escape(resource)}[.\[]", line):
            continue
        arm = re.split(r"/providers/", line, flags=re.I)
        if len(arm) > 1:
            # Import examples alternate ARM type and instance name. Preserve child types.
            segments = re.split(r"[\s|`\x22']", arm[-1])[0].strip("/").split("/")
            if len(segments) >= 3 and len(segments) % 2 == 1:
                types.add("/".join([segments[0], *segments[1::2]]))
    return resource, next(iter(types)) if len(types) == 1 else None, commit


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--index-commit", default=INDEX)
    args = parser.parse_args()
    if not re.fullmatch(r"[0-9a-f]{40}", args.index_commit):
        parser.error("Supply a full upstream Git commit.")
    modules, indexes = [], {}
    for language in ("Bicep", "Terraform"):
        for kind in ("Resource", "Pattern"):
            file = f"{language}{kind}Modules.csv"
            url = f"https://raw.githubusercontent.com/Azure/Azure-Verified-Modules/{args.index_commit}/docs/static/module-indexes/{file}"
            raw = fetch(url)
            indexes[file] = hashlib.sha256(raw).hexdigest()
            rows = list(csv.DictReader(io.StringIO(raw.decode("utf-8-sig"))))
            if not rows or not all(r.get("ModuleStatus") and r.get("ModuleName") for r in rows):
                raise ValueError(f"Incomplete index {file}")
            modules.extend((language, kind.lower(), row) for row in rows if row["ModuleStatus"] in {"Available", "Orphaned"})
    with (ROOT / "catalog/avm-workload-scopes.csv").open(encoding="utf-8", newline="") as scopes:
        native_roots = {Path(row["starter"]) / "terraform" for row in csv.DictReader(scopes)}
    paths = subprocess.check_output(["git", "ls-files", "-z", "--", "*/terraform/*.tf"], cwd=ROOT).decode().split("\0")
    resources = {resource for file in paths if file and Path(file).parent in native_roots
                 for resource in re.findall(r'^\s*resource\s+"(azurerm_[\w]+)"', (ROOT / file).read_text(encoding="utf-8-sig"), re.M)}
    with ThreadPoolExecutor(max_workers=12) as pool:
        records = list(pool.map(registry_record, modules))
        imports = list(pool.map(import_mapping, sorted(resources)))
    crosswalk = {name: arm for name, arm, _ in imports}
    snapshot = ROOT / "catalog/avm-source-snapshot.json"
    header = dict(index_commit=args.index_commit, index_sha256=indexes, azurerm_commit=AZURERM,
                  azurerm3_commit=AZURERM3, azurerm3_imports=[name for name, arm, ref in imports if arm and ref == AZURERM3])
    with snapshot.open("w", encoding="utf-8", newline="\n") as output:
        output.write(json.dumps(header, indent=2)[:-2] + ',\n  "modules": [\n')
        output.write(",\n".join("    " + json.dumps(row, ensure_ascii=False) for row in records))
        output.write('\n  ],\n  "terraform_import_types": ' + json.dumps(crosswalk, indent=4) + "\n}\n")
    print(f"Recorded {len(records)} published index entries, {sum(bool(r['release']) for r in records)} with stable registry versions.")


if __name__ == "__main__":
    main()
