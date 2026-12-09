"""Check shipped terraform.tfvars.example files against their provider-free input declarations.

Install python-hcl2 7.x. Run:
    python scripts/audit-terraform-examples.py --terraform terraform --output examples.json

The check uses a disposable, resource-free module containing the starter's original
variable declarations and an output referencing every input. Terraform checks types
and validation rules. Values for documented secret inputs are synthetic for this run.
The report contains input names and diagnostic summaries, never supplied credentials.
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import tempfile

import hcl2


REPO = Path(__file__).resolve().parents[1]


def variable_declarations(root):
    blocks, declarations = [], {}
    for path in sorted(root.glob("*.tf")):
        source = path.read_text(encoding="utf-8-sig")
        if not re.search(r'^\s*variable\s+"', source, re.M):
            continue
        lines = source.splitlines(keepends=True)
        for group in hcl2.loads(source, with_meta=True).get("variable", []):
            for name, variable in group.items():
                if name in declarations:
                    raise ValueError(f"Duplicate declaration {name}")
                declarations[name] = variable
                blocks.append("".join(lines[variable["__start_line__"] - 1:variable["__end_line__"]]))
    return declarations, blocks


def fixture(name):
    if name.endswith(("password", "shared_key", "client_secret", "access_token")):
        return secrets.token_urlsafe(24) + "aA9!"
    if name in ("admin_ssh_public_key", "ssh_public_key"):
        return (REPO / "scripts" / "fixtures" / "terraform-test.pub").read_text().strip()
    raise ValueError(f"Missing synthetic fixture for documented runtime variable {name}")


def dropped_keys(example, planned, name):
    """Terraform silently drops extra attributes when converting a map to a typed object."""
    if isinstance(example, dict) and isinstance(planned, dict):
        missing = {f"{name}.{key}" for key in example.keys() - planned.keys()}
        for key in example.keys() & planned.keys():
            missing.update(dropped_keys(example[key], planned[key], f"{name}.{key}"))
        return missing
    if isinstance(example, list) and isinstance(planned, list):
        # A set may reorder items. An attribute is lost when no converted item can retain it.
        missing = set()
        for item in example:
            candidates = [dropped_keys(item, result, name + "[]") for result in planned]
            if candidates:
                missing.update(set.intersection(*candidates))
        return missing
    return set()


def check(sample, cli):
    root = sample.parent
    result = dict(root=root.relative_to(REPO).as_posix(), status="failed", diagnostics=[])
    try:
        source = sample.read_text(encoding="utf-8-sig")
        values = hcl2.loads(source)
        declarations, blocks = variable_declarations(root)
        required = {k for k, v in declarations.items() if "default" not in v}
        documented = set(re.findall(r'^\s*#.*?\bTF_VAR_([\w-]+)\b', source, re.M))
        external = sorted((required - values.keys()) & documented)
        result.update(
            inputs=sorted(values), runtime_inputs=external,
            unknown=sorted(values.keys() - declarations.keys()),
            missing=sorted(required - values.keys() - set(external)),
            input_sha256=hashlib.sha256(("\n".join(blocks) + "\0" + source).encode()).hexdigest(),
        )
        with tempfile.TemporaryDirectory(prefix="tfvars-check-") as folder:
            work = Path(folder)
            # Terraform validates every declared input during plan. Ephemeral values cannot be persisted in outputs.
            refs = "\n".join(f"    {name} = var.{name}" for name, spec in sorted(declarations.items())
                             if not spec.get("ephemeral", False))
            blocks.append('output "checked_inputs" {\n  sensitive = true\n  value = {\n' + refs + '\n  }\n}\n')
            (work / "variables.tf").write_text("\n".join(blocks), encoding="utf-8")
            (work / "example.tfvars").write_text(source, encoding="utf-8")
            env = {k: v for k, v in os.environ.items() if not k.startswith(("TF_", "ARM_"))}
            env.update(TF_INPUT="0", TF_IN_AUTOMATION="1", CHECKPOINT_DISABLE="1")
            for name in external:
                env["TF_VAR_" + name] = fixture(name)
            args = [cli, "plan", "-input=false", "-lock=false", "-refresh=false", "-json", "-var-file=example.tfvars", "-out=example.tfplan"]
            plan = subprocess.run(args, env=env, cwd=work, capture_output=True, encoding="utf-8", errors="replace", timeout=90)
            for line in plan.stdout.splitlines():
                event = json.loads(line)
                if event.get("type") == "diagnostic":
                    item = event["diagnostic"]
                    location = item.get("range", {})
                    entry = dict(severity=item["severity"], summary=item["summary"])
                    if location:
                        entry.update(file=location["filename"], line=location["start"]["line"])
                    if entry not in result["diagnostics"]:
                        result["diagnostics"].append(entry)
            if plan.returncode == 0:
                shown = subprocess.check_output([cli, "show", "-json", "example.tfplan"], env=env, cwd=work, timeout=90)
                converted = json.loads(shown)["planned_values"]["outputs"]["checked_inputs"]["value"]
                for name in values.keys() & converted.keys():
                    result["unknown"].extend(sorted(dropped_keys(values[name], converted[name], name)))
                result["unknown"].sort()
            if plan.returncode == 0 and not result["missing"] and not result["unknown"] and not result["diagnostics"]:
                result["status"] = "passed"
            elif plan.returncode and not result["diagnostics"]:
                result["diagnostics"].append(dict(severity="error", summary="Terraform plan failed with no JSON diagnostic"))
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        result["diagnostics"].append(dict(severity="error", summary=type(error).__name__))
    except Exception as error:
        # Some HCL parser exceptions embed source literals. Report only their class.
        if type(error).__module__.startswith(("lark.", "hcl2.")):
            result["diagnostics"].append(dict(severity="error", summary=type(error).__name__))
        else:
            raise
    return result


CREDENTIAL_NAME = re.compile(
    r"(?:password|passwd|private_?key|shared_?key|client_?secret|access_?token|refresh_?token|"
    r"api_?key|access_?key|account_?key|connection_?string|sas_?key|^psk)$", re.I
)


def literal_credentials(sources):
    """Flag literal provider password/token arguments and nonempty secret-shaped variable defaults."""
    findings = []
    for path in sources:
        source = path.read_text(encoding="utf-8-sig")
        for line, text in enumerate(source.splitlines(), 1):
            assignment = re.match(r'^\s*([\w-]+)\s*=\s*"([^"\n]+)"\s*(?:#|//|$)', text)
            if assignment and CREDENTIAL_NAME.search(assignment[1]) and "${" not in assignment[2]:
                findings.append(dict(file=path.relative_to(REPO).as_posix(), line=line, field=assignment[1], kind="literal-argument"))
        if not re.search(r'^\s*variable\s+"', source, re.M):
            continue
        for group in hcl2.loads(source, with_meta=True).get("variable", []):
            for name, variable in group.items():
                if CREDENTIAL_NAME.search(name) and isinstance(variable.get("default"), str) and variable["default"]:
                    findings.append(dict(file=path.relative_to(REPO).as_posix(), line=variable["__start_line__"],
                                         field=name, kind="nonempty-default"))
    return findings


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--terraform", default="terraform")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--jobs", type=int, default=4)
    args = parser.parse_args()
    cli = shutil.which(args.terraform)
    if not cli or args.jobs < 1:
        parser.error("Provide a Terraform executable and at least one worker")
    sources = subprocess.check_output(["git", "ls-files", "-z", "*terraform.tfvars.example"], cwd=REPO)
    samples = sorted(REPO / os.fsdecode(p) for p in sources.split(b"\0") if p)
    with ThreadPoolExecutor(max_workers=args.jobs) as workers:
        rows = list(workers.map(lambda sample: check(sample, cli), samples))
    version = json.loads(subprocess.check_output([cli, "version", "-json"], cwd=REPO))
    tracked_tf = subprocess.check_output(["git", "ls-files", "-z", "*.tf"], cwd=REPO)
    configurations = sorted(REPO / os.fsdecode(p) for p in tracked_tf.split(b"\0") if p)
    findings = literal_credentials(configurations)
    passed = sum(r["status"] == "passed" for r in rows)
    report = dict(terraform=version["terraform_version"], python_hcl2=hcl2.__version__,
                  command="terraform plan -input=false -lock=false -refresh=false -json -var-file=example.tfvars -out=example.tfplan",
                  conversion_check="terraform show -json example.tfplan (in a temporary directory)",
                  scope="Variable declarations and example values only. Resource/provider configuration and Azure deployment are excluded.",
                  checked=len(samples), passed=passed, roots=rows, credential_scan=dict(
                      terraform_files=len(configurations), findings=findings,
                      scope="Literal credential-shaped provider arguments and nonempty secret-shaped input defaults."))
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"{passed}/{len(samples)} example input plans passed")
    print(f"{len(findings)} literal credential findings across {len(configurations)} Terraform files")
    return int(passed != len(samples) or bool(findings))


if __name__ == "__main__":
    raise SystemExit(main())
