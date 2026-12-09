"""Check the Event Hubs worker and its environment in the compiled ARM template."""
import argparse
import json
from pathlib import Path
import subprocess


def check(template):
    parameters = template["parameters"]
    assert parameters["functionAppRuntime"]["defaultValue"] == "dotnet-isolated"
    assert parameters["functionAppRuntimeVersion"]["defaultValue"] == "10.0"
    assert set(parameters["functionAppPlanType"]["allowedValues"]) == {"Premium", "Dedicated"}
    resources = template["resources"].values() if isinstance(template["resources"], dict) else template["resources"]
    app = next(r for r in resources if r["type"] == "Microsoft.Web/sites")
    plan = next(r for r in resources if r["type"] == "Microsoft.Web/serverfarms")
    assert "condition" not in plan and "serverfarms" in app["properties"]["serverFarmId"]
    site = app["properties"]["siteConfig"]
    assert "DOTNET-ISOLATED|" in site["linuxFxVersion"] and "DOTNET|" not in site["linuxFxVersion"]
    assert "dotnet-isolated" in template["variables"]["workerRuntime"]
    settings = str(site["appSettings"])
    assert "FUNCTIONS_WORKER_RUNTIME" in settings and "workerRuntime" in settings
    assert all(name in settings for name in ("EventHubConnection", "EventHubName", "StorageConnection"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    path = Path(__file__).resolve().parents[1] / "main.bicep"
    template = json.loads(subprocess.check_output([args.bicep, "build", str(path), "--no-restore", "--stdout"], encoding="utf-8"))
    check(template)
    print("Event Hubs worker, service plan and binding settings passed.")
