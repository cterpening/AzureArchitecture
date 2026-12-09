"""Exercise vault retention, regional restore, diagnostics and optional VM enrollment offline."""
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
    defaults = snapshot(cli, work, "")
    resources = {r["type"]: r for r in defaults}
    vault = resources["Microsoft.RecoveryServices/vaults"]
    assert vault["properties"]["redundancySettings"] == {
        "standardTierStorageRedundancy": "GeoRedundant", "crossRegionRestore": "Enabled"}
    assert vault["properties"]["securitySettings"]["softDeleteSettings"]["softDeleteState"] == "Enabled"
    policy = resources["Microsoft.RecoveryServices/vaults/backupPolicies"]
    props = policy["properties"]
    assert props["schedulePolicy"]["scheduleRunFrequency"] == "Daily" and props["timeZone"] == "UTC"
    assert props["schedulePolicy"]["scheduleRunTimes"][0].endswith("02:00:00Z")
    retention = props["retentionPolicy"]
    assert retention["weeklySchedule"]["daysOfTheWeek"] == ["Sunday"]
    assert retention["monthlySchedule"]["retentionScheduleWeekly"] == {"daysOfTheWeek": ["Sunday"], "weeksOfTheMonth": ["First"]}
    for period, count in (("daily", 7), ("weekly", 4), ("monthly", 12)):
        assert retention[period + "Schedule"]["retentionDuration"]["count"] == count
    assert resources["Microsoft.Insights/diagnosticSettings"]["properties"]["logs"] == [{"categoryGroup": "allLogs", "enabled": True}]
    assert not any(r["type"].endswith("/protectedItems") for r in defaults)
    opted = snapshot(cli, work, """param enableMonitoring = false
param weeklyRetention = 8
param protectedVms = [
  { resourceGroup: 'source-a', name: 'vm-a' }
  { resourceGroup: 'source-b', name: 'vm-b' }
]""")
    assert not any(r["type"] in {"Microsoft.Insights/diagnosticSettings", "Microsoft.OperationalInsights/workspaces"} for r in opted)
    updated = next(r for r in opted if r["type"].endswith("/backupPolicies"))
    assert updated["properties"]["retentionPolicy"]["weeklySchedule"]["retentionDuration"]["count"] == 8
    items = [r for r in opted if r["type"].endswith("/protectedItems")]
    assert len(items) == 2
    for suffix in ("a", "b"):
        key = f"source-{suffix};vm-{suffix}"
        item = next(r for r in items if r["name"].endswith(f"/vm;iaasvmcontainerv2;{key}"))
        assert f"/Azure/iaasvmcontainer;iaasvmcontainerv2;{key}/" in item["name"]
        assert item["properties"]["sourceResourceId"].lower() == (
            f"/subscriptions/{SUBSCRIPTION}/resourceGroups/source-{suffix}/providers/Microsoft.Compute/virtualMachines/vm-{suffix}".lower())
        assert item["properties"]["policyId"].endswith("/backupPolicies/" + updated["name"].split("/")[-1])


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
