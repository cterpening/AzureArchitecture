"""Run the mocked topology tests and inspect the AVM's private telemetry deployments."""

import argparse
import json
from pathlib import Path
import subprocess
import sys


DEFAULT_RUN = "default_hub_spokes_and_egress"
TELEMETRY_RUN = "monitoring_disabled_keeps_firewall_and_routes"


def check_telemetry(run, changes):
    resources = [resource for resource in changes if "create" in resource["change"]["actions"]]
    deployments = {
        resource["address"]
        for resource in resources
        if resource["type"] == "azapi_resource"
        and resource["change"]["after"]["type"].split("@")[0] == "Microsoft.Resources/deployments"
    }
    if run != TELEMETRY_RUN:
        if deployments:
            return f"Unexpected telemetry with the default opt-out: {', '.join(sorted(deployments))}"
        return None

    # The VNet AVMs also propagate the opt-in to several nested modules.
    expected = {
        "module.hub.azapi_resource.telemetry[0]",
        'module.spoke["app1"].azapi_resource.telemetry[0]',
        'module.spoke["app2"].azapi_resource.telemetry[0]',
    }
    missing = expected - deployments
    if missing:
        return f"Missing opt-in AVM deployments: {', '.join(sorted(missing))}"
    if any(resource["type"] == "azurerm_monitor_diagnostic_setting" for resource in resources):
        return "Opting into AVM telemetry unexpectedly enabled Azure Monitor diagnostics."
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--terraform", default="terraform", help="Terraform executable to use")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    command = [args.terraform, "test", "-json", "-verbose", "-no-color"]
    seen = set()
    failed = False
    try:
        with subprocess.Popen(command, cwd=root, stdout=subprocess.PIPE, text=True, encoding="utf-8") as process:
            for line in process.stdout:
                try:
                    event = json.loads(line)
                except json.JSONDecodeError:
                    print(f"Invalid Terraform JSON output: {line[:240].strip()}", file=sys.stderr)
                    failed = True
                    continue
                if event["type"] == "test_plan" and event["@testfile"].replace("\\", "/") == "tests/topology.tftest.hcl":
                    run = event["@testrun"]
                    # This case ends at the expected resource precondition, before a plan exists.
                    if run == "reject_inspection_without_firewall":
                        continue
                    changes = event["test_plan"].get("resource_changes")
                    if not changes:
                        print(f"{run}: Terraform returned no resource changes to inspect.", file=sys.stderr)
                        failed = True
                        continue
                    seen.add(run)
                    error = check_telemetry(run, changes)
                    if error:
                        print(f"{run}: {error}", file=sys.stderr)
                        failed = True
                elif event["type"] == "diagnostic":
                    diagnostic = event["diagnostic"]
                    print(f"{diagnostic['summary']}: {diagnostic['detail']}", file=sys.stderr)
                elif event["type"] == "test_summary" or (
                    event["type"] == "test_run" and event["test_run"]["progress"] == "complete"
                ):
                    print(event["@message"])
    except OSError as exc:
        print(f"Could not run Terraform: {exc}", file=sys.stderr)
        return 1

    if process.returncode:
        return process.returncode
    missing_plans = {DEFAULT_RUN, TELEMETRY_RUN} - seen
    if missing_plans:
        print(f"Missing required Terraform plans: {', '.join(sorted(missing_plans))}", file=sys.stderr)
        return 1
    if failed:
        return 1
    print("Verified the default AVM telemetry opt-out and explicit opt-in with monitoring disabled.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
