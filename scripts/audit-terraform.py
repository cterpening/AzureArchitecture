"""Check tracked Terraform configurations in disposable copies with Git, Python and Terraform.

Run from a checkout with all provider packages available through an unpacked filesystem
mirror, or omit --plugin-dir to use Terraform's configured provider installers.
AVM variants also download pinned registry modules during init.
Install python-hcl2 7.x to verify their module and mock-provider declarations. Example:

    python scripts/audit-terraform.py --plugin-dir /path/to/mirror --jobs 4 --output audit.json

Repeat --root with a starter folder or a Terraform working directory. Active roots without native
suites receive a mock default and monitoring-off workspace contract. The template receives static checks.
Incomplete or failing checks return a nonzero exit code. Each root records diagnostics,
provider versions and the SHA-256 of its input files as present in this checkout.
"""

import argparse
from collections import Counter, defaultdict
from concurrent.futures import ThreadPoolExecutor, as_completed
from contextlib import contextmanager
from datetime import date
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import stat
import subprocess
import sys
import tempfile
import threading
import time


REPO = Path(__file__).resolve().parents[1]


def cleanup_path(directory):
    """Use a lexical Win32 extended path so long provider filenames can be unlinked."""
    path = os.path.abspath(directory)
    if os.name != "nt" or path.startswith("\\\\?\\"):
        return path
    if path.startswith("\\\\"):
        return "\\\\?\\UNC\\" + path[2:]
    return "\\\\?\\" + path


def remove_module_git_file(function, path, failure):
    # Git clones mark pack files read-only on Windows. Limit attribute changes
    # to private, unlinked Git files in Terraform's installed module tree.
    error = failure[1]
    parts = Path(path).parts
    if (os.name == "nt" and function is os.unlink and isinstance(error, PermissionError)
            and any(parts[i:i + 2] == (".terraform", "modules") and ".git" in parts[i + 2:-1]
                    for i in range(len(parts) - 2))):
        info = os.lstat(path)
        if (stat.S_ISREG(info.st_mode) and info.st_nlink == 1
                and info.st_file_attributes & stat.FILE_ATTRIBUTE_READONLY):
            os.chmod(path, stat.S_IWRITE)
            os.unlink(path)
            return
    raise error


@contextmanager
def audit_directory(*, dir=None, prefix=None):
    """Only clean the directory created here. Cleanup must preserve the audit result."""
    directory = tempfile.mkdtemp(dir=dir, prefix=prefix)
    try:
        yield directory
    finally:
        target = cleanup_path(directory)
        for delay in (0.05, 0.15, 0.4, 1.0, None):
            try:
                shutil.rmtree(target, onerror=remove_module_git_file)
                break
            except OSError as error:
                if isinstance(error, FileNotFoundError) and not os.path.lexists(target):
                    break
                # A provider process or filesystem filter can briefly hold a file
                # open. Never change attributes on hard links to the provider mirror.
                if delay is None or getattr(error, "winerror", None) not in (5, 32, 33, 145):
                    print(f"Warning: deferred cleanup of Terraform audit directory {directory}: {error}",
                          file=sys.stderr)
                    break
                time.sleep(delay)

# Expectations are independent of the configurations under test. A renamed,
# removed or accidentally unconditional workspace must fail the corresponding test.
WORKSPACE_NAMES = {
    "ai-ml/ai-content-safety": "law", "compute/aks-workload-identity": "law",
    "compute/azure-spring-apps-v2": "law", "compute/container-apps-dapr": "law",
    "devops/site-recovery": "law", "governance/azure-advisor": "this",
    "hybrid/arc-enabled-sql": "law", "integration/communication-services": "law",
    "integration/event-grid-mqtt": "law", "security/azure-sentinel-siem": "sentinel",
    "security/defender-for-cloud": "law", "web/cdn-blob-static-site": "law",
}
ALWAYS_ON_WORKSPACES = {
    "ai-ml/ai-foundry-llm-fine-tuning", "ai-ml/aml-batch-inference",
    "ai-ml/azure-ai-foundry-agent-baseline", "ai-ml/azure-machine-learning-studio",
    "ai-ml/mlops-v2", "ai-ml/responsible-ai-dashboard",
    "devops/grafana-prometheus", "devops/monitor-alerts-action-groups",
    "devops/monitor-workbooks", "devops/service-health-alerts", "governance/azure-advisor",
    "governance/cost-management", "integration/event-hubs-functions-performance",
    "security/azure-sentinel-siem",
}

# Cluster, registry and assignment labels belong to each starter's access contract.
AKS_KUBELET_FIXTURES = {
    "ai-ml/aks-azure-ai-foundry": ("main", "main", "aks_acr_pull"),
    "compute/aks-baseline": ("aks", "acr", "aks_acr"),
    "compute/aks-dapr-microservices": ("main", "main", "aks_acr_pull"),
    "compute/aks-keda-autoscaling": ("main", "main", "aks_acr_pull"),
    "compute/aks-secure-baseline-pci": ("main", "main", "aks_acr_pull"),
}


def aks_kubelet_fixture(work, source, cluster, registry, assignment):
    """Model the generated identity at the cluster output without changing its configuration."""
    import hcl2

    config = hcl2.loads(source)
    clusters = [body["azurerm_kubernetes_cluster"][cluster] for body in config.get("resource", [])
                if cluster in body.get("azurerm_kubernetes_cluster", {})]
    lookup = f"azurerm_kubernetes_cluster.{cluster}.kubelet_identity[0]"
    bindings = [block["kubelet_identity"] for block in config.get("locals", []) if "kubelet_identity" in block]
    generated = (len(clusters) == 1 and "kubelet_identity" not in clusters[0]
                 and all("kubelet_identity" not in block for block in clusters[0].get("dynamic", []))
                 and bindings == ["${" + lookup + "}"])
    subscription = "/subscriptions/00000000-0000-0000-0000-000000000003"
    account = subscription + "/resourceGroups/test/providers/Microsoft.ContainerRegistry/registries/testregistry"
    principal = "00000000-0000-0000-0000-000000000010"
    if generated:
        # The traversal still depends on the real cluster. Only the test copy
        # supplies a value when Terraform's mock returns an empty nested block.
        (work / "audit_kubelet_override.tf").write_text(f'''locals {{
  kubelet_identity = try({lookup}, {{
    client_id                 = "00000000-0000-0000-0000-000000000011"
    object_id                 = "{principal}"
    user_assigned_identity_id = "{subscription}/resourceGroups/MC-test/providers/Microsoft.ManagedIdentity/userAssignedIdentities/kubelet"
  }})
}}
''', encoding="utf-8")
    registry_override = f'''override_resource {{
  target          = azurerm_container_registry.{registry}
  override_during = plan
  values          = {{ id = "{account}" }}
}}'''
    role = "azurerm_role_assignment." + assignment
    assertion = f'''
  assert {{
    condition = (
      {str(generated).lower()} &&
      {role}.principal_id == "{principal}" &&
      {role}.role_definition_name == "AcrPull" &&
      {role}.scope == azurerm_container_registry.{registry}.id
    )
    error_message = "AKS must generate its kubelet identity and grant it AcrPull on the starter registry."
  }}
'''
    return registry_override, assertion


def configuration_providers(source):
    explicit = re.findall(r'^[ \t]*provider\s+"([\w-]+)"', source, re.M)
    implicit = re.findall(r'^[ \t]*(?:resource|data)\s+"([a-z0-9]+)_', source, re.M)
    return set(explicit + implicit) - {"terraform"}


def shared_suite(work, root, source):
    # These inputs are synthetic values for offline provider-schema tests.
    required = set()
    for name, body in re.findall(r'^variable\s+"([^"]+)"\s*\{(.*?)^\}', source, re.M | re.S):
        if not re.search(r'^\s*default\s*=', body, re.M):
            required.add(name)
    fixture = {
        "project_name": "audit", "environment": "dev", "resource_group_name": "rg-audit",
        "cluster_name": "aks-audit", "dns_prefix": "aksaudit", "acr_name": "acraudit",
        "sql_aad_admin_login": "audit-admin", "apim_publisher_name": "Audit",
        "apim_publisher_email": "audit@example.org", "on_premises_gateway_ip": "192.0.2.1",
        "sap_sid": "AUD", "subscription_id": "00000000-0000-0000-0000-000000000001",
        "sql_aad_admin_object_id": "00000000-0000-0000-0000-000000000002",
        "agent_public_key_certificate": "AQAB",
        "service_principal_client_id": "00000000-0000-0000-0000-000000000004",
    }
    # Values only reach mocked providers in the temporary copy.
    for name in required:
        if name.endswith(("password", "shared_key", "client_secret", "access_token")):
            fixture[name] = secrets.token_urlsafe(24) + "Aa9!"
    for name in ("ssh_public_key", "admin_ssh_public_key"):
        fixture[name] = (REPO / "scripts" / "fixtures" / "terraform-test.pub").read_text().strip()
    missing = required - fixture.keys()
    if missing:
        raise ValueError(f"Missing synthetic mock inputs: {sorted(missing)}")
    blocks = []
    for provider in sorted(configuration_providers(source)):
        if provider == "azurerm":
            blocks.append('''mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000001"
      object_id = "00000000-0000-0000-0000-000000000002"
      client_id = "00000000-0000-0000-0000-000000000004"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
  mock_data "azurerm_subscription" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000003"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
  mock_data "azurerm_policy_set_definition" {
    defaults = { id = "/providers/Microsoft.Authorization/policySetDefinitions/test" }
  }
}''')
        else:
            blocks.append(f'mock_provider "{provider}" {{}}')
    if required:
        assignments = [f"  {key} = {json.dumps(fixture[key])}" for key in sorted(required)]
        blocks.append("variables {\n" + "\n".join(assignments) + "\n}")
    workspace = "azurerm_log_analytics_workspace." + WORKSPACE_NAMES.get(root, "main")
    kubelet_assertion = ""
    if root in AKS_KUBELET_FIXTURES:
        registry_override, kubelet_assertion = aks_kubelet_fixture(work, source, *AKS_KUBELET_FIXTURES[root])
        blocks.append(registry_override)
    for enabled in (True, False):
        run_name = "default_monitoring" if enabled else "monitoring_opt_out"
        override = "" if enabled else "  variables { enable_monitoring = false }\n"
        condition = f"length({workspace}) == {int(enabled)}"
        if root in ALWAYS_ON_WORKSPACES:
            condition = f'{workspace}.sku == "PerGB2018"'
        blocks.append(f'''run "{run_name}" {{
  command = plan
{override}
  assert {{
    condition = {condition}
    error_message = "Unexpected Log Analytics workspace plan for {run_name}."
  }}
{kubelet_assertion}}}''')
    tests = work / "tests"
    tests.mkdir(exist_ok=True)
    (tests / "monitoring-contract.tftest.hcl").write_text("\n\n".join(blocks) + "\n", encoding="utf-8")
    return "aks-generated-kubelet-fixture" if kubelet_assertion else "shared-workspace-contract"


def starter_name(root):
    """Workspace expectations belong to the starter, independent of its Terraform directory."""
    return (root.parent if root.name == "terraform" else root).as_posix()


def selected_roots(requested, roots):
    """Accept a Terraform working directory or the enclosing starter directory."""
    if not requested:
        return set(roots)
    selected = set()
    for name in requested:
        path = Path(name)
        if path not in roots and path / "terraform" in roots:
            path = path / "terraform"
        selected.add(path)
    return selected


def tracked_roots():
    listing = subprocess.check_output(["git", "ls-files", "-z"], cwd=REPO)
    files = [Path(os.fsdecode(name)) for name in listing.split(b"\0") if name]
    roots = {path.parent for path in files if path.name.endswith((".tf", ".tf.json"))}
    contents = defaultdict(list)
    for path in files:
        for parent in path.parents:
            if parent in roots:
                contents[parent].append(path)
                break
    tracked = set(files)
    for root, owned in contents.items():
        # A native module and its tests can read shared assets in the starter folder.
        # Limit interpolated filenames to tracked matches in the declared directory.
        dependencies = set()
        for config in owned:
            if not ((config.parent == root and config.suffix == ".tf") or
                    (config.name.endswith(".tftest.hcl") and config.parent in (root, root / "tests"))):
                continue
            source = (REPO / config).read_text(encoding="utf-8-sig")
            for raw in re.findall(r'\b(?:file|filebase64|filesha256|templatefile)\(\s*"([^"\r\n]+)"', source):
                candidate = Path(os.path.normpath(root / raw.removeprefix("${path.module}/")))
                if candidate in tracked:
                    dependencies.add(candidate)
                elif "${" in candidate.name:
                    literals = re.split(r'\$\{[\w.-]+\}', candidate.name)
                    pattern = re.compile(".+".join(map(re.escape, literals)))
                    dependencies.update(p for p in tracked if p.parent == candidate.parent and pattern.fullmatch(p.name))
        owned.extend(sorted(dependencies.difference(owned)))
    return contents


def diagnostic(item):
    location = item.get("range", {})
    result = dict(severity=item["severity"], summary=item["summary"], detail=item.get("detail", ""))
    if location:
        result.update(file=location["filename"], line=location["start"]["line"])
    return result


def starter_suites(root):
    # Terraform loads suites from the root and its test directory. Downloaded
    # modules may ship their own examples and tests under .terraform/modules.
    return [path for folder in (root, root / "tests") for pattern in ("*.tftest.hcl", "*.tftest.json")
            for path in folder.glob(pattern)]


# Transitive providers from the installed module trees, reviewed per exact release.
with Path(__file__).with_name("avm-module-providers.json").open(encoding="utf-8") as pins:
    REVIEWED_AVM_PROVIDERS = {
        (source, version): set(names)
        for source, versions in json.load(pins).items()
        for version, names in versions.items()
    }


def mock_only(root):
    tests = starter_suites(root)
    if any(path.suffix == ".json" for path in tests) or list(root.glob("*.tf.json")):
        return False
    providers = set()
    for source in root.glob("*.tf"):
        config = source.read_text(encoding="utf-8-sig")
        # Preserve quoted strings while turning HCL comments between tokens into spaces.
        config = re.sub(r'"(?:\\.|[^"\\])*"|/\*.*?\*/|//[^\n]*|#[^\n]*',
                        lambda token: token[0] if token[0].startswith('"') else " ",
                        config, flags=re.S)
        if re.search(r'\bdata\s+"(?:terraform_remote_state|external)"', config):
            return False
        if re.search(r'\b(?:module\s+"|alias\s*=(?!=))', config):
            try:
                import hcl2
                from lark.exceptions import UnexpectedInput
            except ImportError:
                return False
            try:
                declarations = hcl2.loads(config)
                if any("alias" in body for item in declarations.get("provider", []) for body in item.values()):
                    return False
                for item in declarations.get("module", []):
                    for module in item.values():
                        inherited = REVIEWED_AVM_PROVIDERS.get((module.get("source"), module.get("version")))
                        if inherited is None or "providers" in module:
                            return False
                        providers.update(inherited)
            except (UnexpectedInput, ValueError, TypeError, AttributeError):
                return False
        providers.update(configuration_providers(config))
    for path in tests:
        source = path.read_text(encoding="utf-8-sig")
        # The limited checker only accepts the plain HCL test forms it inspects.
        # Comments or heredocs spanning lines could conceal a run or command.
        if "/*" in source or "<<" in source:
            return False
        source = re.sub(r'(?m)^[ \t]*(?:#|//).*$', '', source)
        runs = re.findall(r'^run\s+"[^"]+"\s*\{(.*?)^}', source, re.M | re.S)
        mocked = set(re.findall(r'^mock_provider\s+"([\w-]+)"', source, re.M))
        if (not runs or not providers.issubset(mocked)
                or len(re.findall(r'^[ \t]*run\s+', source, re.M)) != len(runs)
                or any(not re.search(r'^\s*command\s*=\s*plan\s*$', run, re.M) for run in runs)
                or re.search(r'\b(?:alias|providers)\s*=(?!=)', source)
                or re.search(r'\b(?:module|provider)\s+(?:"[^"]+"\s*)?\{', source)):
            return False
    return bool(tests)


def aks_mock_targets(work, errors, graph):
    """Find the largest resource subgraph independent of missing Azure-generated AKS identities."""
    nodes = set(re.findall(r'^\s*"([^"]+)" \[label=', graph, re.M))
    edges = re.findall(r'^\s*"([^"]+)" -> "([^"]+)";', graph, re.M)
    excluded = set()
    for error in errors:
        if error["summary"] != "Invalid index" or not error.get("file") or not error.get("line"):
            return [], []
        lines = (work / error["file"]).read_text(encoding="utf-8-sig").splitlines()
        line = lines[error["line"] - 1]
        cluster = re.search(r'\b(azurerm_kubernetes_cluster\.[\w-]+)\.(?:kubelet_identity|key_vault_secrets_provider|oms_agent|kube_config)\[0\]', line)
        if not cluster:
            return [], []
        declarations = re.findall(r'^(output|resource|data)\s+"([^"]+)"(?:\s+"([^"]+)")?', "\n".join(lines[:error["line"]]), re.M)
        if not declarations:
            return [], []
        kind, typ, name = declarations[-1]
        # Targeted resources also evaluate associated outputs. For an output that
        # indexes the missing block, omit its producer as well as downstream nodes.
        affected = cluster[1] if kind == "output" else ("data." if kind == "data" else "") + typ + "." + name
        if affected not in nodes:
            return [], []
        excluded.add(affected)
    while True:
        dependent = {node for node, dependency in edges if dependency in excluded}
        if dependent <= excluded:
            break
        excluded.update(dependent)
    remaining = nodes - excluded
    leaves = remaining - {dependency for node, dependency in edges if node in remaining}
    return sorted(leaves), sorted(excluded)


def input_sha256(root, files, checkout=None):
    """Fingerprint the inputs in a checkout and optionally copy the same bytes for testing."""
    digest = hashlib.sha256()
    for path in sorted(files):
        relative = Path(os.path.relpath(path, root))
        content = (REPO / path).read_bytes()
        if checkout is not None:
            dest = checkout / path
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(content)
        if path.suffix not in (".md", ".bicep", ".png", ".svg") and "bicep" not in path.parts:
            digest.update(relative.as_posix().encode() + b"\0" + content)
    return digest.hexdigest()


def check(root, files, temp, cli, plugin_dir):
    # Each worker processes one root at a time. Share installations within that
    # worker only. Each root keeps its own lock, module data and backend metadata.
    mirror = str(plugin_dir) if plugin_dir else None
    with audit_directory(dir=temp) as work:
        checkout = Path(work)
        fingerprint = input_sha256(root, files, checkout)
        work = checkout / root
        env = {k: v for k, v in os.environ.items() if not k.startswith(("ARM_", "TF_CLI_ARGS", "TF_VAR_"))}
        data = work / ".terraform"
        env.update(TF_IN_AUTOMATION="1", TF_INPUT="0", CHECKPOINT_DISABLE="1", TF_DATA_DIR=str(data))
        cache = Path(temp) / f"plugins-{threading.get_ident()}"
        cache.mkdir(exist_ok=True)
        env["TF_PLUGIN_CACHE_DIR"] = str(cache)
        if plugin_dir:
            # Unpacked mirrors can share large provider binaries without duplicating
            # them per root (notably on Windows where symlinks need privileges).
            # Hard links are local to the volume; init handles other mirror layouts.
            for package in plugin_dir.glob("*/*/*/*/*/*"):
                if package.is_file():
                    dest = data / "providers" / package.relative_to(plugin_dir)
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    try:
                        os.link(package, dest)
                    except OSError:
                        break
        def run(args):
            return subprocess.run([cli, *args], cwd=work, env=env, capture_output=True,
                                  encoding="utf-8", errors="replace", timeout=240)

        args = ["init", "-backend=false", "-input=false", "-no-color"]
        if mirror:
            args.append(f"-plugin-dir={mirror}")
        result = dict(root=root.as_posix(), init="failed", validate="not-run", mock="not-run",
                      input_sha256=fingerprint, diagnostics=[])
        formatted = run(["fmt", "-check", "-recursive", "-no-color"])
        result["fmt"] = "passed" if formatted.returncode == 0 else "failed"
        if formatted.returncode:
            result["fmt_files"] = [line.replace("\\", "/") for line in formatted.stdout.splitlines()]
        init = run(args)
        if init.returncode:
            result["diagnostics"].append(dict(severity="error", summary="Initialization failed",
                                              detail=(init.stderr or init.stdout).strip()))
            return result
        result["init"] = "passed"
        # Provider-free modules produce no dependency lock file after a successful init.
        lockfile = work / ".terraform.lock.hcl"
        lock = lockfile.read_text() if lockfile.is_file() else ""
        result["providers"] = dict(re.findall(r'provider "registry\.terraform\.io/([^"]+)"\s*\{\s*version\s*=\s*"([^"]+)"', lock))
        validated = run(["validate", "-json"])
        validation = json.loads(validated.stdout)
        result["diagnostics"] = [diagnostic(item) for item in validation["diagnostics"]]
        result["validate"] = "failed" if validated.returncode else "passed"
        if validated.returncode:
            return result
        original_suites = starter_suites(work)
        starter = starter_name(root)
        if not original_suites and starter != "_template":
            source = "\n".join(p.read_text(encoding="utf-8-sig") for p in work.glob("*.tf"))
            result["suite"] = shared_suite(work, starter, source)
        elif original_suites:
            result["suite"] = "starter-specific"
            targeted = any(re.search(r'\bplan_options\s*\{[^}]*?\btarget\s*=', suite.read_text(encoding="utf-8-sig"))
                           for suite in original_suites)
            result["mock_scope"] = "targeted" if targeted else "full-plan"
        safe = mock_only(work)
        if not safe:
            result["mock"] = "manual-review" if original_suites or "suite" in result else "no-suite"
            return result
        def mock_plan():
            args = ["test", "-json", "-no-color"]
            if (work / "tests" / "audit.tfvars.json").is_file():
                args.append("-var-file=tests/audit.tfvars.json")
            tested = run(args)
            diagnostics, summary = [], {}
            for line in tested.stdout.splitlines():
                event = json.loads(line)
                if event.get("type") == "diagnostic":
                    diagnostics.append(diagnostic(event["diagnostic"]))
                if event.get("type") == "test_summary":
                    summary = event["test_summary"]
            passed = (tested.returncode == 0 and summary.get("status") == "pass" and summary.get("passed", 0) > 0
                      and not any(summary.get(k) for k in ("failed", "errored", "skipped")))
            return passed, summary, diagnostics

        passed, summary, diagnostics = mock_plan()
        result.update(mock="passed" if passed else "failed", mock_runs=summary)
        result["diagnostics"].extend(diagnostics)
        # The AzureRM SDK exposes the Azure-created AKS kubelet identity as a
        # nested block. A native Terraform mock leaves it empty. Keep the full
        # failure and run both cases over every unaffected dependency branch.
        errors = [d for d in diagnostics if d["severity"] == "error"]
        if result.get("suite") == "shared-workspace-contract" and errors and all(e["summary"] == "Invalid index" for e in errors):
            graph = run(["graph"])
            targets, excluded = aks_mock_targets(work, errors, graph.stdout)
        else:
            targets, excluded = [], []
        if targets:
            suite = work / "tests" / "monitoring-contract.tftest.hcl"
            plan_options = "  plan_options { target = [" + ", ".join(targets) + "] }\n"
            suite.write_text(suite.read_text().replace("  command = plan\n", "  command = plan\n" + plan_options), encoding="utf-8")
            passed_target, subset, extra = mock_plan()
            result.update(targets=targets, excluded=excluded, targeted_mock_runs=subset)
            result["diagnostics"].extend(extra)
            if passed_target:
                result["mock"] = "partial"
        return result


def build_report(rows, version, mirror):
    def normalized(path):
        return hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest()

    return dict(
        date=date.today().isoformat(), terraform=version["terraform_version"], platform=version["platform"],
        checker_sha256_lf=normalized(Path(__file__)),
        ssh_fixture_sha256_lf=normalized(REPO / "scripts" / "fixtures" / "terraform-test.pub"),
        fmt_command="terraform fmt -check -recursive -no-color",
        init_command="terraform init -backend=false -input=false -no-color" + (" -plugin-dir=<mirror>" if mirror else ""),
        validate_command="terraform validate -json", mock_command="terraform test -json -no-color",
        scope="Tracked Terraform root modules, including the starter template. Select --root to reproduce a single result.",
        checking="Provider schema validation and credential-free mock plans. Live Azure deployment and service availability are unverified.",
        suites={
            "shared-workspace-contract": "Default and monitoring-off plans with assertions for the Log Analytics workspace.",
            "aks-generated-kubelet-fixture": "Full-graph default and monitoring-off plans with a synthetic Azure-generated kubelet output in the disposable copy and assertions for the registry role, principal and scope.",
            "starter-specific": "Assertions in the starter's own test files. A targeted suite uses an explicit subset of resources.",
            "partial": "The full plan encountered missing Azure-generated AKS identity data in the mock. Both targeted scenarios passed for the recorded subgraph.",
            "no-suite": "The reusable starter template has formatting, initialization and schema validation only.",
        },
        counts={key: dict(Counter(row[key] for row in rows)) for key in ("fmt", "init", "validate", "mock")},
        roots=sorted(rows, key=lambda row: row["root"]),
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--terraform", default="terraform")
    parser.add_argument("--plugin-dir", type=Path, help="Terraform filesystem mirror for offline installation")
    parser.add_argument("--jobs", type=int, default=4)
    scope = parser.add_mutually_exclusive_group()
    scope.add_argument("--root", action="append", help="Check this starter folder or Terraform working directory; repeat as needed")
    scope.add_argument("--native-only", action="store_true",
                       help="Audit original starters, companions and template, excluding AVM variants")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--results-dir", type=Path, help="Write each completed result immediately for investigation")
    args = parser.parse_args()
    cli = shutil.which(args.terraform)
    if not cli:
        parser.error("Terraform CLI could not be located")
    version = json.loads(subprocess.check_output([cli, "version", "-json"], cwd=REPO))
    contents = tracked_roots()
    selected = selected_roots(args.root, contents)
    if args.native_only:
        selected = {root for root in selected if "AVM_Terraform" not in root.parts}
    if selected - set(contents):
        parser.error(f"Unknown Terraform roots: {selected - set(contents)}")
    mirror = args.plugin_dir.resolve() if args.plugin_dir else None
    rows = []
    if args.results_dir:
        args.results_dir.mkdir(exist_ok=True, parents=True)
    with audit_directory(prefix="tf-audit-") as temp, ThreadPoolExecutor(max_workers=args.jobs) as pool:
        jobs = {pool.submit(check, root, contents[root], temp, cli, mirror): root for root in sorted(selected)}
        for n, job in enumerate(as_completed(jobs), 1):
            try:
                rows.append(job.result())
            except (OSError, subprocess.SubprocessError, ValueError) as error:
                rows.append(dict(root=jobs[job].as_posix(), fmt="unknown", init="unknown", validate="unknown", mock="unknown",
                                 diagnostics=[dict(severity="error", summary="Checker error", detail=str(error))]))
            if args.results_dir:
                name = jobs[job].as_posix().replace("/", "--") + ".json"
                (args.results_dir / name).write_text(json.dumps(rows[-1], indent=2), encoding="utf-8")
            if n % 25 == 0 or n == len(jobs):
                print(f"{n}/{len(jobs)} checked", flush=True)
    report = build_report(rows, version, mirror)
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return int(any(row["fmt"] != "passed" or row["validate"] != "passed"
                   or row["mock"] in ("failed", "partial", "manual-review", "unknown") for row in rows))


if __name__ == "__main__":
    raise SystemExit(main())
