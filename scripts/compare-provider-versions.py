"""Compare repository roots with pinned candidate providers from a filesystem mirror or the registry.

Install python-hcl2 7.x. No backend, Azure subscription, Kubernetes context or Terraform state is needed.
Only disposable copies receive provider overrides. Full diagnostics are written to --output.
"""

import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor, as_completed
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

import hcl2


SCRIPT = Path(__file__).resolve()
SPEC = importlib.util.spec_from_file_location("terraform_audit", SCRIPT.with_name("audit-terraform.py"))
audit = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(audit)
CANDIDATES = {"hashicorp/azurerm": "5.16.0", "azure/azapi": "2.14.0",
              "hashicorp/azuread": "3.10.0", "hashicorp/random": "3.9.1"}


def required_providers(root, candidates):
    providers = {}
    used = set()
    for path in sorted(root.glob("*.tf")):
        text = path.read_text(encoding="utf-8-sig")
        used.update(audit.configuration_providers(text))
        if "required_providers" not in text:
            continue
        for terraform in hcl2.loads(text).get("terraform", []):
            for declarations in terraform.get("required_providers", []):
                for name, attrs in declarations.items():
                    source = attrs["source"].lower()
                    providers[name] = dict(attrs)
                    if source in candidates:
                        providers[name]["version"] = "= " + candidates[source]
    for name in used - providers.keys():
        source = "hashicorp/" + name
        providers[name] = {"source": source, "version": "= " + candidates[source] if source in candidates else ">= 0"}
    return providers


def override(providers):
    if not providers:
        return ""
    lines = ["terraform {", "  required_providers {"]
    for name, attrs in sorted(providers.items()):
        if attrs.keys() != {"source", "version"}:
            raise ValueError(f"Additional provider fields for {name} require review: {sorted(attrs)}")
        lines.extend([f"    {name} = {{", f'      source  = "{attrs["source"]}"', f'      version = "{attrs["version"]}"', "    }"])
    return "\n".join([*lines, "  }", "}", ""])


def run(cli, args, work, data):
    env = {k: v for k, v in os.environ.items() if not k.startswith(("ARM_", "TF_", "AZURE_"))}
    env.update(TF_DATA_DIR=str(data), TF_IN_AUTOMATION="1", TF_INPUT="0", CHECKPOINT_DISABLE="1")
    return subprocess.run([cli, *args], cwd=work, env=env, capture_output=True, text=True,
                          encoding="utf-8", errors="replace", timeout=240)


def initialize(cli, work, plugin_dir):
    args = ["init", "-backend=false", "-input=false", "-no-color"]
    if plugin_dir:
        args.append(f"-plugin-dir={plugin_dir.resolve()}")
    return run(cli, args, work, work / ".terraform")


def check(cli, root, files, seed, declaration, temp, plugin_dir):
    result = dict(root=root.as_posix(), validate="not-run", mock="not-run", diagnostics=[])
    with audit.audit_directory(dir=temp) as directory:
        checkout = Path(directory)
        result["input_sha256"] = audit.input_sha256(root, files, checkout)
        work = checkout / root
        if declaration:
            (work / "zz_candidate_override.tf").write_text(declaration, encoding="utf-8")
        if seed is None:
            # Initialize real module calls inside their private checkout. The
            # shared seeds contain only provider declarations, never child modules.
            lock = work / ".terraform.lock.hcl"
            lock.unlink(missing_ok=True)
            initialized = initialize(cli, work, plugin_dir)
            if initialized.returncode:
                result.update(init="failed", diagnostics=[dict(severity="error", summary="Initialization failed",
                              detail=(initialized.stderr or initialized.stdout).strip())])
                return result
            data = work / ".terraform"
        else:
            lock = seed / ".terraform.lock.hcl"
            shutil.copy(lock, work)
            data = seed / ".terraform"
        locked = lock.read_text() if lock.is_file() else ""
        result["providers"] = dict(re.findall(r'provider "registry\.terraform\.io/([^"]+)" \{\s*version\s*=\s*"([^"]+)"', locked))
        validation = run(cli, ["validate", "-json"], work, data)
        document = json.loads(validation.stdout)
        result["validate"] = "passed" if validation.returncode == 0 else "failed"
        result["diagnostics"] = [audit.diagnostic(d) for d in document["diagnostics"]]
        if validation.returncode:
            return result
        original = audit.starter_suites(work)
        result["suite"] = "starter-specific" if original else "shared-workspace-contract"
        starter = audit.starter_name(root)
        if not original and starter != "_template":
            source = "\n".join(p.read_text(encoding="utf-8-sig") for p in work.glob("*.tf"))
            result["suite"] = audit.shared_suite(work, starter, source)
        if not audit.mock_only(work):
            result["mock"] = "no-suite" if starter == "_template" else "manual-review"
            if result["mock"] == "no-suite":
                result.pop("suite")
            return result
        args = ["test", "-no-color", "-json"]
        if (work / "tests/audit.tfvars.json").exists():
            args.append("-var-file=tests/audit.tfvars.json")
        test = run(cli, args, work, data)
        for line in test.stdout.splitlines():
            event = json.loads(line)
            if event["type"] == "diagnostic":
                result["diagnostics"].append(audit.diagnostic(event["diagnostic"]))
            if event["type"] == "test_summary":
                result["runs"] = event["test_summary"]
        summary = result.get("runs", {})
        passed = (test.returncode == 0 and summary.get("status") == "pass" and summary.get("passed", 0) > 0
                  and not any(summary.get(k) for k in ("failed", "errored", "skipped")))
        result["mock"] = "passed" if passed else "failed"
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--terraform", default="terraform")
    parser.add_argument("--plugin-dir", type=Path, help="Native filesystem mirror; defaults to Terraform's provider installer")
    parser.add_argument("--jobs", default=4, type=int)
    parser.add_argument("--candidate", action="append", metavar="SOURCE=VERSION",
                        help="Override only this provider, repeatable. Other providers retain their source constraints.")
    scope = parser.add_mutually_exclusive_group()
    scope.add_argument("--root", action="append", help="Check this starter folder or Terraform working directory, repeatable")
    scope.add_argument("--native-only", action="store_true",
                       help="Compare original starters, companions and template, excluding AVM variants")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    candidates = CANDIDATES.copy() if not args.candidate else {}
    for requested in args.candidate or []:
        source, _, version = requested.partition("=")
        if source not in CANDIDATES or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
            parser.error(f"Expected a known provider source and exact release version, got {requested}")
        candidates[source] = version
    cli = shutil.which(args.terraform)
    if not cli:
        parser.error("Terraform executable not found")
    roots = audit.tracked_roots()
    selected = sorted(audit.selected_roots(args.root, roots))
    if args.native_only:
        selected = [root for root in selected if "AVM_Terraform" not in root.parts]
    unknown = set(selected) - roots.keys()
    if unknown:
        parser.error(f"Unrecognized Terraform roots: {', '.join(map(str, sorted(unknown)))}")
    configurations = {root: required_providers(audit.REPO / root, candidates) for root in selected}
    if args.candidate and not args.root:
        configurations = {root: providers for root, providers in configurations.items()
                          if any(p["source"].lower() in candidates for p in providers.values())}
    rows = []
    with audit.audit_directory(prefix="tf-candidate-") as directory:
        temp = Path(directory)
        seeds = {}
        jobs = {}
        with ThreadPoolExecutor(max_workers=args.jobs) as pool:
            for root, providers in configurations.items():
                declaration = override(providers)
                has_modules = any(re.search(r'\bmodule\s+"', source.read_text(encoding="utf-8-sig"))
                                  for source in (audit.REPO / root).glob("*.tf"))
                use_seed = bool(declaration) and not has_modules
                if use_seed and declaration not in seeds:
                    seed = temp / f"seed-{len(seeds)}"
                    seed.mkdir()
                    (seed / "main.tf").write_text(declaration, encoding="utf-8")
                    initialized = initialize(cli, seed, args.plugin_dir)
                    if initialized.returncode:
                        raise RuntimeError(initialized.stderr)
                    seeds[declaration] = seed
                seed = seeds[declaration] if use_seed else None
                job = pool.submit(check, cli, root, roots[root], seed, declaration, temp, args.plugin_dir)
                jobs[job] = root
            for n, job in enumerate(as_completed(jobs), 1):
                try:
                    rows.append(job.result())
                except (OSError, ValueError, subprocess.SubprocessError) as error:
                    rows.append(dict(root=jobs[job].as_posix(), validate="checker-error", mock="not-run",
                                     diagnostics=[dict(severity="error", summary="Checker error", detail=str(error))]))
                if n % 25 == 0 or n == len(jobs):
                    print(f"{n}/{len(jobs)} roots: {dict(Counter(row['validate'] for row in rows))}", flush=True)
    report = dict(commit=subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=audit.REPO, text=True).strip(),
                  terraform=json.loads(subprocess.check_output([cli, "version", "-json"]))["terraform_version"],
                  candidates=candidates, roots=sorted(rows, key=lambda r: r["root"]))
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return int(any(row["validate"] == "checker-error" for row in rows))


if __name__ == "__main__":
    raise SystemExit(main())
