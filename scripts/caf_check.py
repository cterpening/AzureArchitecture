"""Static CAF checks and changed-starter Terraform validation for the CAF workflow."""
import argparse
import datetime
import json
import os
from pathlib import Path
import re
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
EXCEPTIONS = Path(__file__).with_name("caf-diagnostic-exceptions.json")
TAGS = ("Environment", "Workload", "ManagedBy", "Owner", "CostCenter", "DataClassification")
SUPPORT = {"azurerm_resource_group", "azurerm_user_assigned_identity", "azurerm_log_analytics_workspace"}
# Each exception applies only to the listed starter, resource types and module pins.
NETWORK_IDENTITY_REASON = "The network, NSG, monitoring and flow-log resources have no workload identity."
IDENTITY_EXCEPTIONS = {
    "networking/expressroute-vpn-coexist/private-peering": {
        "reason": "The circuit, BGP peering and gateway connection expose no managed identity. The supplied gateway is managed separately.",
        "resources": {"azurerm_express_route_circuit", "azurerm_express_route_circuit_peering",
                      "azurerm_virtual_network_gateway_connection", "azurerm_monitor_diagnostic_setting"},
        "modules": {},
    },
    "networking/network-security-module": {
        "reason": NETWORK_IDENTITY_REASON,
        "resources": {"azurerm_virtual_network", "azurerm_network_security_group",
                      "azurerm_monitor_diagnostic_setting", "azurerm_network_watcher_flow_log"},
        "modules": {},
    },
    "networking/network-security-module/AVM_Terraform": {
        "reason": NETWORK_IDENTITY_REASON,
        "resources": {"azurerm_virtual_network", "azurerm_monitor_diagnostic_setting",
                      "azurerm_network_watcher_flow_log"},
        "modules": {"nsg_tier": {"source": "Azure/avm-res-network-networksecuritygroup/azurerm",
                                 "version": "0.7.0"}},
    },
    "compute/azure-container-apps-jobs/atlas-private-link": {
        "resources": {"azurerm_private_endpoint", "mongodbatlas_advanced_cluster",
                      "mongodbatlas_privatelink_endpoint", "mongodbatlas_privatelink_endpoint_service"},
        "modules": {},
        "reason": "The Azure private endpoint has no managed identity property. The cluster and regional "
                  "service binding are Atlas resources. The consuming job owns its database credential. "
                  "[Private endpoint schema](https://learn.microsoft.com/azure/templates/microsoft.network/"
                  "2024-05-01/privateendpoints)",
    },
    "storage/netapp-cross-region/enterprise-share": {
        "resources": {"azurerm_netapp_volume", "azurerm_monitor_diagnostic_setting"},
        "modules": {},
        "reason": "The two volumes and their metric settings have no managed identity. The existing NetApp "
                  "account owns the identity for account-level operations. "
                  "[Volume schema](https://learn.microsoft.com/azure/templates/microsoft.netapp/2025-01-01/"
                  "netappaccounts/capacitypools/volumes) · "
                  "[Account schema](https://learn.microsoft.com/azure/templates/microsoft.netapp/2025-01-01/netappaccounts)",
    },
}
RESOURCE = re.compile(r'(?m)^\s*resource\s+"([^"]+)"\s+"[^"]+"\s*\{')
ARM_TYPE = re.compile(r'(?im)^\s*"?type"?\s*[:=]\s*"(Microsoft\.[^"]+)"')
AZAPI = re.compile(r'(?m)^[ \t]*resource\s+"azapi_resource"\s+"[^"]+"\s*\{')
AZAPI_TOKENS = re.compile(r'(?P<diagnostic>\btype\s*=\s*"Microsoft\.Insights/diagnosticSettings@'
                          r'\d{4}-\d{2}-\d{2}(?:-preview)?")|"(?:\\.|[^"\\])*"|[{}]', re.I)
IDENTITY = re.compile(r'\bidentity\s*\{[^}]*\btype\s*=\s*"(?:SystemAssigned|UserAssigned)(?:,\s*(?:SystemAssigned|UserAssigned))*"', re.I)
COMMENTS = re.compile(r'"(?:\\.|[^"\\])*"|/\*[\s\S]*?\*/|//[^\n]*|\#[^\n]*')
MODULE_START = re.compile(r'(?m)^[ \t]*module\s+(?:"([^"]+)"|[\w-]+)\s*\{')
MODULE_TOKENS = re.compile(
    r'(?m)^[ \t]*(source|version)\s*=\s*"([^"\n]+)"[ \t]*$'
    r'|^[ \t]*(managed_identities)\s*=\s*\{\s*system_assigned\s*=\s*true'
    r'(?:\s*,?\s*user_assigned_resource_ids\s*=\s*\[\s*\])?\s*\}'
    r'|^[ \t]*(dev_center_identity|identity)\s*=\s*\{\s*type\s*=\s*"SystemAssigned"\s*\}'
    r'|^[ \t]*(identity)\s*=\s*\[\s*\{\s*type\s*=\s*"SystemAssigned"\s*\}\s*\]'
    r'|"(?:\\.|[^"\\])*"|[{}]')
# Mask HCL heredocs before examining any declaration. Quoted strings and
# comments are consumed first so embedded heredoc markers remain literal.
SOURCE_TOKENS = re.compile(
    r'"(?:\\.|[^"\\])*"|/\*[\s\S]*?\*/|//[^\n]*|\#[^\n]*'
    r'|<<-?(?P<delimiter>[A-Za-z_][A-Za-z_0-9-]*)[ \t]*\r?\n'
    r'[\s\S]*?^[ \t]*(?P=delimiter)[ \t]*\r?$', re.M)
# Each pin's workload declares the identity from the indicated input, or
# creates the identity as its primary resource. A changed pin requires review.
AVM_IDENTITIES = {
    ("Azure/avm-ptn-policyassignment/azurerm", "0.2.2"): "identity",
    ("Azure/avm-res-apimanagement-service/azurerm", "0.10.0"): "managed_identities",
    ("Azure/avm-res-batch-batchaccount/azurerm", "0.3.0"): "identity_list",
    ("Azure/avm-res-cache-redis/azurerm", "0.5.0"): "managed_identities",
    ("Azure/avm-res-cognitiveservices-account/azurerm", "0.14.0"): "managed_identities",
    ("Azure/avm-res-compute-virtualmachine/azurerm", "0.22.1"): "managed_identities",
    ("Azure/avm-res-containerinstance-containergroup/azurerm", "0.3.0"): "managed_identities",
    ("Azure/avm-res-containerregistry-registry/azurerm", "0.9.0"): "managed_identities",
    ("Azure/avm-res-containerservice-managedcluster/azurerm", "0.9.0"): "managed_identities",
    ("Azure/avm-res-dashboard-grafana/azurerm", "0.1.0"): "managed_identities",
    ("Azure/avm-res-datafactory-factory/azurerm", "0.3.0"): "managed_identities",
    ("Azure/avm-res-dataprotection-backupvault/azurerm", "1.2.0"): "managed_identities",
    ("Azure/avm-res-devcenter-devcenter/azurerm", "0.2.0"): "dev_center_identity",
    ("Azure/avm-res-documentdb-databaseaccount/azurerm", "0.13.0"): "managed_identities",
    ("Azure/avm-res-eventhub-namespace/azurerm", "0.2.0"): "managed_identities",
    ("Azure/avm-res-kusto-cluster/azurerm", "0.3.0"): "managed_identities",
    ("Azure/avm-res-logic-workflow/azurerm", "0.2.0"): "managed_identities",
    ("Azure/avm-res-machinelearningservices-workspace/azurerm", "0.10.0"): "managed_identities",
    ("Azure/avm-res-managedidentity-userassignedidentity/azurerm", "0.6.0"): "primary",
    ("Azure/avm-res-purview-account/azure", "0.1.0"): "managed_identities",
    ("Azure/avm-res-recoveryservices-vault/azurerm", "1.4.0"): "managed_identities",
    ("Azure/avm-res-search-searchservice/azurerm", "0.4.0"): "managed_identities",
    ("Azure/avm-res-servicebus-namespace/azurerm", "0.5.0"): "managed_identities",
    ("Azure/avm-res-signalrservice-webpubsub/azure", "0.2.0"): "managed_identities",
    ("Azure/avm-res-sql-managedinstance/azurerm", "0.3.3"): "managed_identities",
    ("Azure/avm-res-sql-server/azurerm", "0.3.0"): "managed_identities",
    ("Azure/avm-res-storage-storageaccount/azurerm", "0.11.0"): "managed_identities",
    ("Azure/avm-res-synapse-workspace/azurerm", "0.2.0"): "managed_identities",
    ("Azure/avm-res-web-site/azurerm", "0.25.1"): "managed_identities",
}
LOGS = "https://learn.microsoft.com/azure/azure-monitor/reference/logs-index"
METRICS = "https://learn.microsoft.com/azure/azure-monitor/reference/metrics-index"
RADIUS_BINDINGS = {
    Path("hybrid/arc-enabled-kubernetes/adaptive-apps/recipes") / target
    for target in ("connected", "edge")
}


DIRECTORY_PILOT = Path("security/pim-conditional-access/exchange-pilot/terraform")
BINDING_BLOCK = re.compile(r'\s*(?:variable|output)\s+""\s*\{')
DIRECTORY_BLOCK = re.compile(
    r'\s*(?:(?:locals|terraform)|(?:variable|output)\s+"[^"]*"|provider\s+"azuread"'
    r'|resource\s+"azuread_conditional_access_policy"\s+"[^"]*")\s*\{'
)


def only_reviewed_blocks(directory, allowed):
    """Keep ARM checks active when a reviewed binding or tenant policy acquires new block types."""
    if any(directory.glob("*.tf.json")):
        return False
    for source in directory.glob("*.tf"):
        content = source.read_text(encoding="utf-8-sig")
        def mask(token):
            if allowed is DIRECTORY_BLOCK and token[0] in ('"azuread"', '"azuread_conditional_access_policy"'):
                return token[0]
            return '""' if token[0].startswith('"') else " "

        content = SOURCE_TOKENS.sub(mask, content)
        # Strings, heredocs and comments can contain braces or apparent block declarations.
        cursor = 0
        while content[cursor:].strip():
            header = allowed.match(content, cursor)
            if not header:
                return False
            cursor = header.end()
            depth = 1
            for brace in re.finditer(r"[{}]", content[cursor:]):
                depth += 1 if brace[0] == "{" else -1
                if depth == 0:
                    cursor += brace.end()
                    break
            else:
                return False
    return True


def starter_roots(root):
    """Find deployable main.tf files, including nested custom starter folders."""
    roots = set()
    for directory, folders, files in os.walk(root):
        relative = Path(directory).relative_to(root)
        excluded = {"modules", "tests", "examples"}
        if relative == Path("."):
            excluded.update({"catalog", "scripts"})
        folders[:] = [name for name in folders if not name.startswith((".", "_")) and name not in excluded]
        if len(relative.parts) >= 2 and "main.tf" in files:
            roots.add(relative)
    return roots


# These companions only configure existing resources. Their workspace/group extensions
# do not expose resource tags or diagnostic categories and run without a managed identity.
EXTENSION_COMPANIONS = {
    Path("industry/sap-on-azure/suse-automation/terraform"): ({"azurerm_role_assignment"}, set()),
    Path("security/defender-for-cloud/workload-benchmark/terraform"): (
        {"azapi_resource"}, {"microsoft.authorization/policyassignments"}),
    Path("security/microsoft-defender-for-cloud/xdr/terraform"): (
        {"azapi_resource", "azurerm_role_assignment"},
        {"microsoft.securityinsights/dataconnectors", "microsoft.operationalinsights/workspaces/savedsearches"}),
}
EXTENSION_TOKENS = re.compile(
    r'(?P<type>\btype\s*=\s*"(?P<arm>Microsoft\.[^"@]+)@\d{4}-\d{2}-\d{2}(?:-preview)?")'
    r'|"(?:\\.|[^"\\])*"|[{}]', re.I)


def reviewed_extensions(directory, expected):
    if any(directory.glob("*.tf.json")):
        return False
    inputs = "\n".join(p.read_text(encoding="utf-8-sig") for p in sorted(directory.glob("*.tf")))
    content = SOURCE_TOKENS.sub(lambda m: m[0] if m[0].startswith('"') else "\n", inputs)
    if MODULE_START.search(content) or IDENTITY.search(content) or set(RESOURCE.findall(content)) != expected[0]:
        return False
    kinds = set()
    for block in AZAPI.finditer(content):
        depth, kind = 1, None
        for token in EXTENSION_TOKENS.finditer(content, block.end()):
            if token[0] == "{":
                depth += 1
            elif token[0] == "}":
                depth -= 1
                if depth == 0:
                    break
            elif depth == 1 and token["arm"]:
                kind = token["arm"].lower()
        if depth or kind not in expected[1]:
            return False
        kinds.add(kind)
    return kinds == expected[1]


def caf_roots(root):
    exclusions = {path: BINDING_BLOCK for path in RADIUS_BINDINGS}
    exclusions[DIRECTORY_PILOT] = DIRECTORY_BLOCK
    return {path for path in starter_roots(root)
            if (path not in exclusions or not only_reviewed_blocks(root / path, exclusions[path]))
            and (path not in EXTENSION_COMPANIONS or not reviewed_extensions(root / path, EXTENSION_COMPANIONS[path]))}


def has_azapi_diagnostics(content):
    for resource in AZAPI.finditer(content):
        depth = 1
        for token in AZAPI_TOKENS.finditer(content, resource.end()):
            if token[0] == "{":
                depth += 1
            elif token[0] == "}":
                depth -= 1
                if depth == 0:
                    break
            elif depth == 1 and token.lastgroup == "diagnostic":
                return True
    return False


def module_declarations(content):
    """Read literal pins and simple identity inputs from each module's own scope."""
    content = SOURCE_TOKENS.sub(lambda m: m[0] if m[0].startswith('"') else "\n", content)
    pins = {}
    has_identity = False
    for module in MODULE_START.finditer(content):
        if "<<" in content or not module[1] or module[1] in pins:
            return None, False
        depth = 1
        attributes = {}
        identity_input = None
        for token in MODULE_TOKENS.finditer(content, module.end()):
            if token[0] == "{":
                depth += 1
            elif token[0] == "}":
                depth -= 1
                if depth == 0:
                    break
            elif depth == 1 and token[1]:
                attributes[token[1]] = token[2]
            elif depth == 1 and (token[3] or token[4] or token[5]):
                identity_input = "identity_list" if token[5] else token[3] or token[4]
        pins[module[1]] = attributes
        reviewed = AVM_IDENTITIES.get((attributes.get("source"), attributes.get("version")))
        has_identity |= bool(reviewed and reviewed in (identity_input, "primary"))
    return pins, has_identity


def starter_checks(directory, exception, identity_exception=None):
    # Terraform evaluates the .tf files directly in a module. A child's identity
    # or diagnostic setting cannot establish that the parent declares one.
    content = "\n".join(f.read_text(encoding="utf-8-sig") for f in sorted(directory.glob("*.tf")))
    content = COMMENTS.sub(lambda m: m[0] if m[0].startswith('"') else "\n", content)
    missing = [tag for tag in TAGS if not re.search(
        rf'(?:^|[{{,])\s*(?:"{tag}"|{tag})\s*=', content, re.M | re.I)]
    resources = set(RESOURCE.findall(content))
    arm_types = set(ARM_TYPE.findall(content))
    modules, module_identity = module_declarations(content)
    has_json = any(directory.glob("*.tf.json"))
    identity = ("azurerm_user_assigned_identity" in resources or bool(IDENTITY.search(content))
                or (module_identity and not has_json))
    identity_status = "Declared" if identity else "Missing"
    if (not identity and identity_exception and not has_json and not arm_types
            and resources == identity_exception["resources"] and modules == identity_exception["modules"]):
        identity_status = "Reviewed exception"
    # Management-group settings can be declared through the dedicated ARM API.
    diagnostic = "azurerm_monitor_diagnostic_setting" in resources or has_azapi_diagnostics(content)
    status = "Declared" if diagnostic else "Missing"
    if not diagnostic and exception:
        # An exception is tied to the inspected resource types, including
        # nested ARM resources. A newly introduced workload needs review.
        metadata_only = "azurerm_resource_group_template_deployment" in resources and not exception.get("arm_types")
        same_template = not metadata_only or bool(re.search(r'(?m)^\s*resources\s*=\s*\[\s*\]', content))
        if (same_template and resources - SUPPORT == set(exception["resources"].split())
                and arm_types == set(exception.get("arm_types", "").split())
                and ("requires" not in exception or re.search(exception["requires"], content))
                and not has_json and modules == exception.get("modules", {})):
            status = "Reviewed exception"
    return missing, identity_status, status


def scan(root, report, fail_on_gap):
    exceptions = json.loads(EXCEPTIONS.read_text(encoding="utf-8"))
    results = {}
    for path in sorted(caf_roots(root)):
        starter = (path.parent if path.name == "terraform" else path).as_posix()
        results[starter] = starter_checks(root / path, exceptions.get(starter), IDENTITY_EXCEPTIONS.get(starter))
    total = len(results)
    gaps = [path for path, (missing, identity, status) in results.items()
            if missing or identity == "Missing" or status == "Missing"]
    passing = total - len(gaps)
    reviewed = [path for path in results if results[path][2] == "Reviewed exception"]
    declared = sum(status == "Declared" for _, _, status in results.values())
    tags = sum(not missing for missing, _, _ in results.values())
    identities = sum(identity == "Declared" for _, identity, _ in results.values())
    identity_exceptions = sum(identity == "Reviewed exception" for _, identity, _ in results.values())
    summary = f"{passing} / {total} starters passed the applicable source checks."
    lines = [
        "# CAF Compliance Scan Report", "", f"**Generated:** {datetime.date.today().isoformat()}", "",
        f"**Patterns scanned:** {total}", "", summary, "",
        "This scan checks each starter's root Terraform module for tag keys, a managed identity declaration "
        "and a diagnostic setting. "
        "Resource-level tag coverage, target eligibility and operational telemetry require separate verification.",
        "", "| Check | Declared | Reviewed exceptions | Missing |", "|---|---:|---:|---:|",
        f"| All six CAF tag keys | {tags} | 0 | {total - tags} |",
        f"| Managed identity | {identities} | {identity_exceptions} | {total - identities - identity_exceptions} |",
        f"| Diagnostic setting | {declared} | {len(reviewed)} | {total - declared - len(reviewed)} |",
        "", "## Per-pattern results", "", "| Pattern | Tags | Managed identity | Diagnostic setting |",
        "|---|---|---|---|",
    ]
    for path, (missing, identity, status) in results.items():
        tag_status = "Missing " + ", ".join(missing) if missing else "Declared"
        lines.append(f"| `{path}` | {tag_status} | {identity} | {status} |")
    if identity_exceptions:
        lines.extend(["", "## Reviewed identity exceptions", "",
                      "Adding a resource type or changing a child module reopens the applicable check.", ""])
        for path, (_, identity, _) in results.items():
            if identity == "Reviewed exception":
                lines.append(f"- `{path}` — {IDENTITY_EXCEPTIONS[path]['reason']}")
    if reviewed:
        lines.extend(["", "## Reviewed diagnostic exceptions", "",
                      f"These decisions concern the primary workload in each starter. See Microsoft's "
                      f"[resource log index]({LOGS}) and [metric index]({METRICS}).", ""])
        for path in reviewed:
            entry = exceptions[path]
            link = f" [Microsoft Learn]({entry['source']})" if entry.get("source") else ""
            lines.append(f"- `{path}` — {entry['reason']}{link}")
    if gaps:
        lines.extend(["", "## Starters with gaps", "", *[f"- `{p}`" for p in gaps]])
    if not total:
        lines.extend(["", "No Terraform starter entry points found."])
    report.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"{summary} Report written to {report}.")
    return bool(total and (not fail_on_gap or not gaps))


def changed_roots(root, base, head):
    # NUL-terminated filenames remain data, including quotes, whitespace and newlines.
    data = subprocess.check_output(
        ["git", "diff", "--name-only", "--no-renames", "-z", f"{base}...{head}", "--", "*.tf"],
        cwd=root)
    roots = starter_roots(root)
    changed = set()
    for name in os.fsdecode(data).split("\0"):
        if name:
            changed.update(parent for parent in Path(name).parents if parent in roots)
    return sorted(changed)


def validate_changed(root, base, head):
    roots = changed_roots(root, base, head)
    failures = []
    for relative in roots:
        directory = root / relative
        print(f"Validating {relative.as_posix()}", flush=True)
        for args in (["init", "-input=false", "-backend=false", "-no-color"], ["validate", "-no-color"]):
            if subprocess.run(["terraform", *args], cwd=directory).returncode:
                failures.append(f"{relative.as_posix()} ({args[0]})")
                break
    if failures:
        print("Terraform failed for " + ", ".join(failures), file=sys.stderr)
    elif not roots:
        print("No changed Terraform starters.")
    return not failures


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    scan_cmd = commands.add_parser("scan")
    scan_cmd.add_argument("--root", type=Path, default=ROOT)
    scan_cmd.add_argument("--report", type=Path, required=True)
    scan_cmd.add_argument("--fail-on-gap", action="store_true")
    changes = commands.add_parser("validate-changed")
    changes.add_argument("--root", type=Path, default=ROOT)
    changes.add_argument("--base", required=True)
    changes.add_argument("--head", required=True)
    args = parser.parse_args()
    if args.command == "scan":
        return not scan(args.root.resolve(), args.report, args.fail_on_gap)
    return not validate_changed(args.root.resolve(), args.base, args.head)


if __name__ == "__main__":
    sys.exit(main())
