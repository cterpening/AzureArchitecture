"""Compile the affected Bicep entry points and check every hosted application stack."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
# Each entry is the concrete Linux stack for every app and slot in that template.
STACKS = {
    "compute/functions-premium-event-driven": ["NODE|24"],
    "integration/event-grid-driven": ["NODE|22"],
    "data/azure-cache-redis": ["NODE|24-lts"],
    "networking/front-door-waf": ["NODE|24-lts"],
    "security/entra-external-id-b2c": ["NODE|24-lts"],
    "web/signalr-realtime": ["NODE|24-lts"],
    "web/app-service-autoscale": ["NODE|24-lts"],
    "devops/cicd-pipeline-azure-devops": ["DOTNETCORE|10.0", "DOTNETCORE|10.0"],
    "reliability/deployment-stamps": ["DOTNETCORE|10.0"],
    "reliability/multi-region-active-active": ["DOTNETCORE|10.0", "DOTNETCORE|10.0"],
}


WORKFLOW_HOSTS = ("integration/logic-apps-enterprise", "integration/logic-apps-standard")


def check_stack(binary, starter):
    path = ROOT / starter / "bicep/main.bicep"
    result = subprocess.run([binary, "build", str(path), "--no-restore", "--stdout"],
                            capture_output=True, text=True, encoding="utf-8")
    if result.returncode:
        raise RuntimeError(result.stderr)
    template = json.loads(result.stdout)
    resources = template["resources"].values() if isinstance(template["resources"], dict) else template["resources"]
    if starter == "compute/azure-virtual-desktop":
        hosts = [item for item in resources if item["type"] == "Microsoft.Compute/virtualMachines"]
        expected = {"publisher": "MicrosoftWindowsDesktop", "offer": "windows-11",
                    "sku": "win11-25h2-avd", "version": "latest"}
        if len(hosts) != 1 or hosts[0]["properties"]["storageProfile"]["imageReference"] != expected:
            raise ValueError("Unexpected Windows multi-session image in the AVD host loop.")
        return
    if starter == "database/managed-redis":
        caches = [item["properties"] for item in resources if item["type"] == "Microsoft.Cache/redis"]
        if len(caches) != 1 or caches[0]["sku"]["name"] != "Premium" or caches[0]["redisVersion"] != "6":
            raise ValueError("The existing classic Premium Redis estate must use the supported engine.")
        return
    if starter in WORKFLOW_HOSTS:
        sites = [resource for resource in resources if resource["type"].lower() == "microsoft.web/sites"]
        if len(sites) != 1 or "workflowapp" not in sites[0]["kind"].lower():
            raise ValueError(f"{starter} must compile a Standard workflow host.")
        settings = {item["name"]: item["value"] for item in sites[0]["properties"]["siteConfig"]["appSettings"]}
        if settings.get("FUNCTIONS_WORKER_RUNTIME") != "dotnet" or settings.get("APP_KIND") != "workflowApp":
            raise ValueError(f"{starter} omitted its required workflow host settings.")
        return
    stacks = [resource["properties"]["siteConfig"]["linuxFxVersion"]
              for resource in resources
              if resource["type"].lower() in {"microsoft.web/sites", "microsoft.web/sites/slots"}]
    if sorted(stacks) != sorted(STACKS[starter]):
        raise ValueError(f"{starter} compiled stacks {stacks}, expected {STACKS[starter]}")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--bicep", default="bicep")
    args = cli.parse_args()
    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(lambda starter: check_stack(args.bicep, starter), [*STACKS, *WORKFLOW_HOSTS, "compute/azure-virtual-desktop", "database/managed-redis"]))
    config = ROOT / "web/static-website/examples/staticwebapp.config.json"
    if json.loads(config.read_text(encoding="utf-8"))["platform"]["apiRuntime"] != "node:22":
        raise ValueError("Static Web Apps managed API must select Node 22.")
    print(f"{len(STACKS)} compiled application stacks, two Windows workflow hosts, AVD, classic Redis and the Static Web Apps managed API sample passed.")
