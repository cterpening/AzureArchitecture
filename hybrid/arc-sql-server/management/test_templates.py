"""Check deployed policy/extension resources, including observation of an existing licensed host."""
import argparse
import json
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT.parents[1] / "scripts" / "avm-bicep-batches"
sys.path.insert(0, str(TOOLS))
snapshot = runpy.run_path(str(TOOLS / "check.py"))["snapshot"]


def main(bicep):
    with tempfile.TemporaryDirectory() as folder:
        root, child = [Path(folder) / (name + ".json") for name in ["main", "sql-management"]]
        for template in [root, child]:
            subprocess.run([bicep, "build", str(ROOT / "bicep" / template.with_suffix(".bicep").name),
                            "--outfile", str(template)], check=True)
        untouched = snapshot(bicep, root, {}, "defaults")
        assert not any("hybridcompute" in r["type"].lower() for r in untouched["predictedResources"])
        root_content = root.read_text(encoding="utf-8-sig")
        entries = json.loads(root_content)["resources"]
        diagnostic, = [r for r in (entries.values() if isinstance(entries, dict) else entries) if r["type"] == "Microsoft.Insights/diagnosticSettings"]
        assert "queryAuditWorkspaceId" in diagnostic["condition"] and diagnostic["properties"]["logs"] == [{"category": "Audit", "enabled": True}]
        assert "osType" in root_content and "machineLocation" in root_content and "not(empty(parameters('arcSqlHost')))" in root_content
        rule = json.loads((ROOT / "management/audit-extension.json").read_text())
        for manage in [False, True]:
            host = {"machineName": "SQLPILOT", "resourceGroupName": "rg-avm-test"}
            if manage:
                host["extension"] = {"licenseType": "LicenseOnly", "excludedInstances": ["SECOND"]}
            result = snapshot(bicep, child, {"host": host, "machineLocation": "eastus2", "osType": "windows"}, "managed" if manage else "observe")
            resources = result["predictedResources"]
            definition, = [r for r in resources if r["type"].lower() == "microsoft.authorization/policydefinitions"]
            assert definition["properties"]["policyRule"] == rule
            assignment, = [r for r in resources if r["type"].lower() == "microsoft.authorization/policyassignments"]
            assert "/microsoft.hybridcompute/machines/sqlpilot/providers/" in assignment["id"].lower()
            extensions = [r for r in resources if r["type"].lower() == "microsoft.hybridcompute/machines/extensions"]
            assert len(extensions) == int(manage)
            if manage:
                assert extensions[0]["properties"]["settings"] == {"SqlManagement": {"IsEnabled": True}, "LicenseType": "LicenseOnly", "ExcludedSqlInstances": ["SECOND"]}
                assert extensions[0]["properties"]["type"] == "WindowsAgent.SqlServer"
                assert rule["then"]["details"]["name"] == "[concat(field('name'), '/WindowsAgent.SqlServer')]"
        print("Default foundation, host-scoped read-only audit and explicitly licensed extension verified.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
