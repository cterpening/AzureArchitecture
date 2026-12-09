"""Reproduce the per-language AVM assessment from the catalog, tracked starters and frozen registry evidence."""
import argparse
from collections import Counter, defaultdict
import csv
import json
from pathlib import Path
import re
import subprocess

import yaml


ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "catalog"
LANGUAGES = ("Terraform", "Bicep")


def evidence(folder, tracked, language, imports):
    """Read declarations in the original root. Follow only reachable local Bicep modules."""
    found = set()
    if language == "Terraform":
        for path in sorted((folder / "terraform").glob("*.tf")):
            if path not in tracked:
                continue
            source = path.read_text(encoding="utf-8-sig")
            types = re.findall(r'^\s*resource\s+"(azurerm_\w+)"', source, re.M)
            found.update(imports[t].lower() for t in types if imports.get(t))
            # AzAPI and inline ARM template deployments can identify an exact ARM
            # type even when the AzureRM import record only identifies a deployment.
            found.update(t.lower() for t in re.findall(
                r'^\s*"?type"?\s*[:=]\s*"(Microsoft\.[\w.]+(?:/[\w.-]+)+)(?:@[\w-]+)?"', source, re.I | re.M))
    else:
        pending = [folder / "bicep/main.bicep"]
        visited = set()
        while pending:
            path = pending.pop()
            if path in visited or path not in tracked:
                continue
            visited.add(path)
            source = path.read_text(encoding="utf-8-sig")
            found.update(t.lower() for t in re.findall(
                r"^\s*resource\s+\w+\s+'(Microsoft\.[^'@]+)@[^']+'\s*=", source, re.M | re.I))
            for ref in re.findall(r"^\s*module\s+\w+\s+'([^']+\.bicep)'", source, re.M):
                pending.append((path.parent / ref).resolve())
    return found


def implementation_pins(entry, tracked):
    """Read exact AVM releases used by this entry and reachable local modules."""
    pins, visited = set(), set()
    pending = [entry]
    while pending:
        path = pending.pop()
        if path in visited or path not in tracked:
            continue
        visited.add(path)
        source = path.read_text(encoding="utf-8-sig")
        if path.suffix == ".tf":
            for body in re.findall(r'^\s*module\s+"[^"]+"\s*\{(.*?)^\}', source, re.M | re.S):
                target = re.search(r'^\s*source\s*=\s*"([^"]+)"', body, re.M)
                if not target:
                    continue
                identifier = target[1]
                if identifier.startswith(("./", "../")):
                    pending.extend((path.parent / identifier).resolve().glob("*.tf"))
                elif identifier.lower().startswith("azure/avm-"):
                    version = re.search(r'^\s*version\s*=\s*"=?\s*(\d+\.\d+\.\d+)"', body, re.M)
                    if not version:
                        raise ValueError(f"Expected an exact AVM version for {identifier} in {path}")
                    pins.add((identifier, version[1]))
        else:
            for ref in re.findall(r"^\s*module\s+\w+\s+'([^']+)'", source, re.M):
                if ref.endswith(".bicep"):
                    pending.append((path.parent / ref).resolve())
                elif ref.startswith("br/public:avm/"):
                    name, version = ref.rsplit(":", 1)
                    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
                        raise ValueError(f"Expected an exact AVM version in {path}: {ref}")
                    pins.add((name, version))
        if path == entry and entry.suffix == ".tf":
            pending.extend(path.parent.glob("*.tf"))
    if not pins:
        raise ValueError(f"Verified variant has no pinned AVM call: {entry}")
    return [dict(source=source, version=version) for source, version in sorted(pins)]


def pin_url(source, version):
    if source.startswith("br/public:"):
        module = source.removeprefix("br/public:")
        return f"https://github.com/Azure/bicep-registry-modules/tree/{module}/{version}/{module}"
    module, _, child = source.partition("//modules/")
    return f"https://registry.terraform.io/modules/{module}/{version}" + (f"/submodules/{child}" if child else "")


def catalog_data():
    entries = yaml.safe_load((CATALOG / "azure-architecture-catalog.yaml").read_text(encoding="utf-8"))["entries"]
    folders = defaultdict(dict)
    for row in entries:
        path = row["path"].rstrip("/")
        for language in LANGUAGES:
            proof = row.get("verification", {}).get("avm_" + language.lower(), {})
            if proof.get("status"):
                folders[path][language] = proof["status"]
        folders.setdefault(path, {})
    with (CATALOG / "avm-workload-scopes.csv").open(encoding="utf-8", newline="") as source:
        scopes = {}
        for row in csv.DictReader(source):
            path = row["starter"]
            if path in scopes or row["scope"] not in {"resource", "scenario"}:
                raise ValueError(f"Invalid or duplicate reviewed workload scope: {path}")
            scopes[path] = row
    if folders.keys() != scopes.keys():
        raise ValueError(f"Reconcile starter scopes: {sorted(folders.keys() ^ scopes.keys())}")
    listing = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT).decode("utf-8")
    return folders, scopes, {ROOT / f for f in listing.split("\0") if f}


def classify(scope, observed, language, resources, names):
    focus = scope["workload_arm_types"].split(";")
    missing, unmatched, parent_matches, matches = [], [], [], []
    mapping = {}
    for arm in focus:
        key = arm.lower()
        if key not in observed:
            missing.append(arm)
            mapping[arm] = {"match": "declaration-unconfirmed"}
            continue
        while "/" in key and (language, key) not in resources:
            key = key.rsplit("/", 1)[0]
        candidates = resources.get((language, key), [])
        if not candidates:
            unmatched.append(arm)
            mapping[arm] = {"match": "no-confirmed-module"}
            continue
        if key != arm.lower():
            parent_matches.append(arm)
        matches.extend(candidates)
        mapping[arm] = {"match": "exact" if key == arm.lower() else "parent",
                        "modules": [m["name"] for m in candidates]}
    hint = scope[language.lower() + "_pattern"]
    pattern = names.get((language, hint)) if hint else None
    if hint and (not pattern or pattern["kind"] != "pattern"):
        raise ValueError(f"Unverified pattern reference {hint} for {scope['starter']}")
    if scope["scope"] == "resource" and matches and not (missing or unmatched or parent_matches):
        fit = "Close"
    elif matches or (pattern and len(missing) < len(focus)):
        fit = "Partial"
    else:
        fit = "Manual"
    return fit, {m["name"]: m for m in matches}, pattern, missing, unmatched, parent_matches, mapping


def compatibility_details(path, language, implemented, review):
    if not review:
        if not implemented:
            raise ValueError(f"Record the reviewed AVM gap for {path} ({language})")
        return {}
    field = "constraint" if implemented else "gap"
    if not isinstance(review.get(field), str) or not review[field].strip():
        raise ValueError(f"Expected a {field} for {path} ({language})")
    details = {field: review[field]}
    for name in ("reviewed_pins", "references"):
        if name in review:
            values = review[name]
            if not isinstance(values, list) or not all(isinstance(v, str) and v.strip() for v in values):
                raise ValueError(f"Invalid {name} for {path} ({language})")
            details[name] = values
    return details


def report():
    folders, scopes, tracked = catalog_data()
    reviews = json.loads((CATALOG / "avm-compatibility.json").read_text(encoding="utf-8"))
    if any(set(row) - {"terraform", "bicep"} for row in reviews.values()):
        raise ValueError("Unknown language in compatibility decisions")
    if set(reviews) - folders.keys():
        raise ValueError("Compatibility entries must name a catalogued starter")
    snapshot = json.loads((CATALOG / "avm-source-snapshot.json").read_text(encoding="utf-8"))
    verified = [m for m in snapshot["modules"] if m["release"] and m["status"] in {"Available", "Orphaned"}]
    names = {(m["language"], m["name"]): m for m in verified}
    resources = defaultdict(list)
    for m in verified:
        if m["arm"]:
            resources[m["language"], m["arm"].lower()].append(m)
    links, sections, counts = {}, [], {language: Counter() for language in LANGUAGES}
    def module_link(m):
        label = m["name"]
        url = ("https://registry.terraform.io/modules/" + m["source"] + "/" + m["release"] if m["language"] == "Terraform"
               else "https://github.com/Azure/bicep-registry-modules/tree/" + label + "/" + m["release"] + "/" + label)
        links[label] = url
        orphaned = " (orphaned)" if m["status"] == "Orphaned" else ""
        return f"[{label} {m['release']}][{label}]{orphaned}"

    previous_category = None
    machine = []
    shipped = {language: [] for language in LANGUAGES}
    for path in sorted(folders):
        category = path.split("/")[0]
        if category != previous_category:
            sections.extend(["", f"### {category}", "", "| Starter and reviewed workload types | Terraform | Bicep |",
                             "| --- | --- | --- |"])
            previous_category = category
        scope = scopes[path]
        folder = ROOT / path
        details = []
        record = {"starter": path}
        for language in LANGUAGES:
            observed = evidence(folder, tracked, language, snapshot["terraform_import_types"])
            fit, matches, pattern, absent, unmatched, parents, mapping = classify(scope, observed, language, resources, names)
            counts[language][fit] += 1
            lines = [f"**{fit}**"]
            suffix = "main.tf" if language == "Terraform" else "main.bicep"
            entry = folder / ("AVM_" + language) / suffix
            status = folders[path].get(language)
            record[language.lower()] = dict(fit=fit.lower(), targets=mapping, pattern=pattern["name"] if pattern else None,
                                            variant=(status or "unverified") if entry in tracked else None)
            if status and entry not in tracked:
                raise ValueError(f"Catalog claims {status} for missing {entry}")
            if entry in tracked:
                lines.append("Variant " + (status or "unverified"))
                if status == "offline_passed":
                    shipped[language].append(path)
                    pins = implementation_pins(entry, tracked)
                    record[language.lower()]["module_pins"] = pins
                    for pin in pins:
                        source, version = pin["source"], pin["version"]
                        name = source.removeprefix("br/public:") if language == "Bicep" else source.split("/")[1]
                        lines.append(f"Tested [{name} {version}]({pin_url(source, version)})")
            review = compatibility_details(path, language, entry in tracked, reviews.get(path, {}).get(language.lower()))
            record[language.lower()].update(review)
            if review:
                detail = review.get("constraint") or review["gap"]
                sources = review.get("references", [])
                if sources:
                    detail += " " + " · ".join(f"[Reference {i}]({url})" for i, url in enumerate(sources, 1))
                lines.append(detail.replace("|", "&#124;"))
            if matches:
                lines.append("Registry candidates: " + ", ".join(module_link(m) for m in matches.values()))
            if pattern:
                lines.append("Pattern to compare: " + module_link(pattern))
            def short(types):
                return ", ".join(t.removeprefix("Microsoft.") for t in types)
            if absent:
                lines.append("Declaration unconfirmed: " + short(absent))
            if unmatched:
                lines.append("No registry-verified type match: " + short(unmatched))
            if parents:
                lines.append("Parent only: " + short(parents))
            if len(matches) > len(scope["workload_arm_types"].split(";")):
                lines.append("Select a module for the deployment scope")
            details.append("<br>".join(lines))
        targets = ", ".join(scope["workload_arm_types"].replace("Microsoft.", "").split(";"))
        sections.append(f"| [{path}](../{path}/README.md)<br>{targets} | {' | '.join(details)} |")
        machine.append(record)
    versions = [(m["language"], m["kind"]) for m in verified]
    upstream = "https://github.com/Azure/Azure-Verified-Modules/tree/" + snapshot["index_commit"] + "/docs/static/module-indexes"
    lines = ["# Azure Verified Modules assessment", "",
             f"Reviewed {len(folders)} distinct starter folders against published resource and pattern modules. Each language was assessed against its own original entry point. A candidate pin is a starting point for testing. Only a row marked `Variant offline_passed` has a checked-in AVM implementation with recorded local verification.", "",
             "| Result | Terraform | Bicep |", "| --- | ---: | ---: |"]
    for fit in ("Close", "Partial", "Manual"):
        lines.append(f"| {fit} | {counts['Terraform'][fit]} | {counts['Bicep'][fit]} |")
    either = set(shipped["Terraform"]) | set(shipped["Bicep"])
    both = set(shipped["Terraform"]) & set(shipped["Bicep"])
    lines.extend([f"| AVM variants verified locally (included above) | {len(shipped['Terraform'])} | {len(shipped['Bicep'])} |", "",
                  f"{len(either)} starters have a locally verified variant. {len(both)} have both languages. {len(folders)-len(either)} retain native implementations in both languages.", "",
                  "**Close** means the starter focuses on a resource whose exact ARM type has a released module. Test the required SKU, API version, settings and default behavior before adopting the pin. **Partial** means a published module covers a workload component or parent, or a related pattern warrants comparison. The rest of a composed scenario, including data-plane configuration, application code and recovery behavior, still requires review. **Manual** means the original language has no confirmed workload declaration or this assessment found no registry-verified match for its declared workload. An unmatched type can have an alternative module or a configurable child resource.", "",
                  "## Using the variants", "",
                  "Open the starter README for the pinned module, run command and local test coverage. A scenario may use an AVM for one workload component and keep other resources in the original language. Terraform adoption requires a state import or move for existing resources. The Bicep comparisons exercise default and custom inputs. The checks run without an Azure deployment.", "",
                  "The table records service restrictions and the reason for retaining a native implementation where compatibility has been reviewed. Recheck those decisions after a module release or service change. [Reviewed compatibility decisions](avm-compatibility.json)", "",
                  "## Evidence and reproduction", "",
                  f"The immutable AVM indexes identify available and orphaned modules, including separately listed Bicep child modules. Of {len(snapshot['modules'])} resource and pattern entries, {len(verified)} also had a stable semantic version in MCR or the Terraform Registry. This yielded {versions.count(('Terraform','resource'))} Terraform resource and {versions.count(('Terraform','pattern'))} pattern entries, and {versions.count(('Bicep','resource'))} Bicep resource and {versions.count(('Bicep','pattern'))} pattern entries. Entries lacking registry confirmation, proposals, deprecated modules and utilities do not establish workload matches. Orphaned matches carry a label. [Microsoft indexes at the reviewed revision]({upstream}) Ãƒâ€šÃ‚Â· [Registry releases and index checksums](avm-source-snapshot.json)", "",
                  "The reviewed scope for each folder names the workload resources. An incidental resource group, diagnostics setting or identity cannot earn a match. A vault or identity can be the workload when the starter explicitly focuses on that service. The comparison follows tracked local Bicep modules, excludes existing-resource declarations, and reads AzureRM declarations in each starter’s `terraform/` folder and literal AzAPI or inline ARM resource types. AzureRM import IDs come from pinned provider documentation. Dynamic types, external data-plane configuration, optional examples, and child types with no independently resolved declaration require inspection. Pattern links are selected by purpose and require an input/output comparison. Shared ARM types such as `Microsoft.Web/sites` do not establish SKU or runtime support. [Reviewed workload scopes](avm-workload-scopes.csv)", "",
                  "Run `python -m pip install PyYAML` followed by `python scripts/assess-avm.py --check` to verify this report offline. To review a newer catalog, run `python scripts/refresh-avm-sources.py --index-commit <full-upstream-SHA>`, review the registry and type changes, and rerun `python scripts/assess-avm.py`. Registry refresh selects the newest stable three-part version reported at refresh time. The checked-in snapshot fixes the versions used below.", "",
                  "The [machine-readable assessment](avm-assessment.json) records each workload type, exact implementation pins, compatibility decisions and independent verification status. Join module IDs to the [source snapshot](avm-source-snapshot.json) for registry coordinates and versions.", "",
                  "## Starter lookup", *sections, ""])
    lines.extend(f"[{name}]: {url}" for name, url in sorted(links.items()))
    return "\n".join(lines) + "\n", "[\n" + ",\n".join("  " + json.dumps(row) for row in machine) + "\n]\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    for extension, content in zip(("md", "json"), report()):
        path = CATALOG / ("avm-assessment." + extension)
        if args.check:
            if not path.is_file() or path.read_text(encoding="utf-8") != content:
                raise SystemExit(f"{path.name} differs. Review inputs and run scripts/assess-avm.py.")
        else:
            path.write_text(content, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
