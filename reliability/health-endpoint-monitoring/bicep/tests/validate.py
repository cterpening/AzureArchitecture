"""Check the web app health probe, global availability test and alert routing."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUBSCRIPTION = "00000000-0000-0000-0000-000000000001"


def snapshot(cli, work, inputs):
    params = work / "case.bicepparam"
    params.write_text("using './main.bicep'\n" + inputs, encoding="utf-8")
    subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                    "--resource-group", "rg-local", "--subscription-id", SUBSCRIPTION], check=True)
    result = json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))
    assert not result["diagnostics"], result["diagnostics"]
    return result["predictedResources"]


def verify(cli, work):
    cases = [
        ("", True, "/health", 99, ""),
        ("param enableMonitoring = false\nparam healthPath = '/ready'", False, "/ready", 99, ""),
        ("param alertEmail = 'ops@example.invalid'\nparam availabilityThreshold = 95", True, "/health", 95, "ops@example.invalid"),
    ]
    for inputs, monitored, path, threshold, recipient in cases:
        resources = {r["type"]: r for r in snapshot(cli, work, inputs)}
        app = resources["Microsoft.Web/sites"]
        config = app["properties"]["siteConfig"]
        assert app["properties"]["httpsOnly"] and app["identity"]["type"] == "SystemAssigned"
        assert config["healthCheckPath"] == path and config["linuxFxVersion"] == "NODE|24-lts" and config["alwaysOn"]
        settings = {v["name"]: v["value"] for v in config["appSettings"]}
        assert settings["WEBSITE_HEALTHCHECK_MAXPINGFAILURES"] == "10"
        assert ("APPLICATIONINSIGHTS_CONNECTION_STRING" in settings) == monitored
        if not monitored:
            assert set(resources) == {"Microsoft.Web/serverfarms", "Microsoft.Web/sites"}
            continue
        insights = resources["Microsoft.Insights/components"]
        workspace = resources["Microsoft.OperationalInsights/workspaces"]
        assert insights["properties"]["WorkspaceResourceId"] == workspace["id"]
        test = resources["Microsoft.Insights/webtests"]
        assert test["kind"] == "standard" and test["tags"]["hidden-link:" + insights["id"]] == "Resource"
        props = test["properties"]
        assert props["Frequency"] == 300 and props["Timeout"] == 30 and len(props["Locations"]) == 3
        assert app["id"] in props["Request"]["RequestUrl"] and path in props["Request"]["RequestUrl"]
        assert props["ValidationRules"] == {"ExpectedHttpStatusCode": 200, "SSLCheck": True, "SSLCertRemainingLifetimeCheck": 7}
        action = resources["Microsoft.Insights/actionGroups"]
        assert [e["emailAddress"] for e in action["properties"]["emailReceivers"]] == ([recipient] if recipient else [])
        alert = resources["Microsoft.Insights/metricAlerts"]["properties"]
        assert alert["scopes"] == [insights["id"]] and alert["severity"] == 1 and alert["windowSize"] == "PT15M"
        assert alert["actions"] == [{"actionGroupId": action["id"]}]
        metric, = alert["criteria"]["allOf"]
        assert metric["metricName"] == "availabilityResults/availabilityPercentage" and metric["threshold"] == threshold
        assert metric["operator"] == "LessThan" and metric["timeAggregation"] == "Average"
        diag = resources["Microsoft.Insights/diagnosticSettings"]
        assert diag["id"].startswith(app["id"] + "/providers/") and diag["properties"]["workspaceId"] == workspace["id"]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as directory:
        work = Path(directory)
        shutil.copyfile(ROOT / "main.bicep", work / "main.bicep")
        verify(cli, work)
    print("Bicep deployment contract passed.")


if __name__ == "__main__":
    main()
