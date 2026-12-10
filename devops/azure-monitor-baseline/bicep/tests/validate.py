"""Compile the entrypoint and evaluate its default and both Arc agent profiles locally."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SUB = "11111111-1111-1111-1111-111111111111"
HOST = f"/subscriptions/{SUB}/resourceGroups/rg-machines/providers/Microsoft.HybridCompute/machines/branch-01"
WORKSPACE = f"/subscriptions/{SUB}/resourceGroups/rg-monitor/providers/Microsoft.OperationalInsights/workspaces/law-monitor"


def snapshot(cli, path, text, group):
    path.write_text(text, encoding="utf-8")
    subprocess.run([cli, "snapshot", str(path), "--mode", "overwrite", "--resource-group", group,
                    "--subscription-id", SUB, "--location", "eastus2"], check=True)
    result = json.loads(path.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
    assert not result["diagnostics"], result["diagnostics"]
    return {item["type"]: item for item in result["predictedResources"]}


def check(cli):
    template = json.loads(subprocess.check_output([cli, "build", str(ROOT / "main.bicep"), "--stdout"]))
    deployment = template["resources"]["arcPerformance"]
    args = deployment["properties"]["parameters"]
    assert "arcHost" in deployment["condition"] and "resourceGroupName" in deployment["resourceGroup"]
    assert "arcMachine" in args["osType"] and ".osType" in args["osType"]
    assert "arcMachine" in args["machineLocation"] and ".location" in args["machineLocation"]
    assert "OperationalInsights/workspaces" in args["workspaceId"]["value"]
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp)
        for file in ROOT.glob("*.bicep"):
            shutil.copyfile(file, directory / file.name)
        base = snapshot(cli, directory / "default.bicepparam", """using './main.bicep'
param projectName = 'monitor'
param environment = 'dev'
param resourceSuffix = '001'
param owner = 'platform'
param costCenter = 'test'
""", "rg-monitor")
        assert "Microsoft.OperationalInsights/workspaces" in base
        assert not any("HybridCompute" in kind or "dataCollection" in kind for kind in base)
        for os, counters in [
            ("linux", [r"Processor(*)\% Processor Time", r"Memory(*)\Available MBytes Memory"]),
            ("Windows", [r"\Processor Information(_Total)\% Processor Time", r"\Memory\Available MBytes"]),
        ]:
            resources = snapshot(cli, directory / f"{os}.bicepparam", f"""using './arc-performance.bicep'
param machineName = 'branch-01'
param machineLocation = 'westus2'
param osType = '{os}'
param baseName = 'monitor-dev-001'
param workspaceId = '{WORKSPACE}'
param workspaceLocation = 'eastus2'
param tags = {{}}
""", "rg-machines")
            agent = resources["Microsoft.HybridCompute/machines/extensions"]
            rule = resources["Microsoft.Insights/dataCollectionRules"]
            association = resources["Microsoft.Insights/dataCollectionRuleAssociations"]
            agent_type = f"AzureMonitor{os.title()}Agent"
            assert agent["id"] == f"{HOST}/extensions/{agent_type}" and agent["location"] == "westus2"
            assert agent["properties"]["type"] == agent_type and agent["properties"]["enableAutomaticUpgrade"]
            assert rule["kind"] == os.title() and rule["location"] == "eastus2"
            source, = rule["properties"]["dataSources"]["performanceCounters"]
            assert source["samplingFrequencyInSeconds"] == 60 and source["counterSpecifiers"] == counters
            flow, = rule["properties"]["dataFlows"]
            dest, = rule["properties"]["destinations"]["logAnalytics"]
            assert source["streams"] == flow["streams"] == ["Microsoft-Perf"]
            assert flow["destinations"] == [dest["name"]] and dest["workspaceResourceId"] == WORKSPACE
            assert association["id"].startswith(HOST + "/providers/Microsoft.Insights/dataCollectionRuleAssociations/")
            assert association["properties"]["dataCollectionRuleId"] == rule["id"]
    print("Verified the baseline and Windows/Linux Arc performance collection.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    check(parser.parse_args().bicep)
