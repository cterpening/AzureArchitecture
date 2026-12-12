"""Exercise Bicep with a synthetic Arc custom location and cluster profile."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

STARTER = Path(__file__).resolve().parents[2]
SUBSCRIPTION = "11111111-1111-1111-1111-111111111111"


def run(cli, *args, expected=True):
    result = subprocess.run([cli, *map(str, args)], capture_output=True, text=True)
    if expected and (result.returncode or result.stderr):
        raise RuntimeError(result.stderr or result.stdout)
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as temporary:
        work = Path(temporary)
        shutil.copytree(STARTER / "bicep", work / "bicep")
        shutil.copytree(STARTER / "tests/fixtures", work / "tests/fixtures")
        sample = work / "bicep/tests/synthetic.bicepparam"
        compiled = run(cli, "build", work / "bicep/main.bicep", "--stdout")
        template = json.loads(compiled.stdout)
        site = template["outputs"]["recoverySite"]["value"]
        assert set(site) == {"subscription", "resourceGroup", "customLocation", "controller"}
        assert "customLocations" in site["customLocation"] and "dcName" in site["controller"]
        params = template["parameters"]
        assert all("defaultValue" not in params[k] for k in ("controllerProfile", "customLocationId", "controllerImage", "location"))
        original = sample.read_text(encoding="utf-8")
        run(cli, "build-params", sample, "--stdout")

        def snapshot(group="test-arc"):
            result = run(cli, "snapshot", sample, "--mode", "overwrite", "--subscription-id", SUBSCRIPTION,
                         "--resource-group", group, "--location", "eastus2", expected=False)
            return result, json.loads(sample.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))

        for enabled in (True, False):
            sample.write_text(original + f"\nparam enableMonitoring = {str(enabled).lower()}\nparam logRetentionDays = 45\n", encoding="utf-8")
            result, snap = snapshot()
            assert result.returncode == 0 and not snap["diagnostics"], (result.stderr, snap["diagnostics"])
            resources = snap["predictedResources"]
            controller, = [r for r in resources if r["type"] == "Microsoft.AzureArcData/dataControllers"]
            workspaces = [r for r in resources if r["type"] == "Microsoft.OperationalInsights/workspaces"]
            assert len(workspaces) == int(enabled) and controller["apiVersion"] == "2026-01-01"
            props = controller["properties"]
            raw = props["k8sRaw"]
            spec = raw["spec"]
            assert controller["extendedLocation"]["name"] in raw["metadata"]["namespace"]
            assert raw["kind"] == "DataController" and raw["metadata"]["name"] == "datacontroller"
            assert props["infrastructure"] == spec["infrastructure"] == "onpremises"
            assert spec["storage"]["logs"]["className"] == "test-logs" and spec["resources"]["controller"]["requests"]["cpu"] == "600m"
            assert spec["docker"]["imageTag"] == "fixture-only" and spec["security"]["allowDumps"] is False
            azure = spec["settings"]["azure"]
            assert azure["connectionMode"] == "direct" and azure["subscription"] == SUBSCRIPTION and azure["resourceGroup"] == "test-arc"
            assert azure["autoUploadLogs"] == azure["autoUploadMetrics"] == str(enabled).lower()
            assert spec["settings"]["controller"] == {"logs.rotation.days": "4", "displayName": controller["name"]}
            assert ("logAnalyticsWorkspaceConfig" in props) == enabled
            if enabled:
                credentials = props["logAnalyticsWorkspaceConfig"]
                assert workspaces[0]["properties"]["retentionInDays"] == 45
                assert workspaces[0]["id"] in credentials["workspaceId"] and "listKeys(" in credentials["primaryKey"]

        result, snap = snapshot(group="unrelated")
        assert "custom location ARM ID" in (result.stderr + json.dumps(snap["diagnostics"]))
        fixture = work / "tests/fixtures/control.json"
        profile = json.loads(fixture.read_text())
        profile["spec"]["settings"]["azure"]["connectionMode"] = "indirect"
        fixture.write_text(json.dumps(profile), encoding="utf-8")
        invalid = run(cli, "build-params", sample, "--stdout", expected=False)
        assert invalid.returncode and "direct" in invalid.stderr
    print("Arc controller Bicep build, parameters, two evaluated snapshots and two invalid configurations passed.")


if __name__ == "__main__":
    main()
