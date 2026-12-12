"""Compile and evaluate the workflow, its rule, release digest and split access grants."""

import argparse
import base64
import hashlib
import json
from pathlib import Path
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[2] / "scripts/avm-bicep-batches"))
from check import build, snapshot


def check(cli):
    release = json.loads((ROOT / "release.json").read_text())
    source = (ROOT / "Respond-PilotIncident.ps1").read_bytes().replace(b"\r\n", b"\n")
    assert (
        release["sha256"] == base64.b64encode(hashlib.sha256(source).digest()).decode()
    )
    inputs = {
        "prefix": "casepilot",
        "location": "eastus2",
        "workspaceName": "pilot-sentinel",
        "automationName": "pilot-runbooks",
        "storageName": "casepilotstorage",
        "subjectId": "00000000-0000-0000-0000-000000000003",
        "approverGroupId": "00000000-0000-0000-0000-000000000004",
        "applicationIdentityId": "00000000-0000-0000-0000-000000000005",
        "sentinelServicePrincipalId": "00000000-0000-0000-0000-000000000006",
        "owner": "security-operations",
        "costCenter": "CC-100",
        "environment": "dev",
    }
    with tempfile.TemporaryDirectory() as scratch:
        template = Path(scratch) / "playbook.json"
        build(cli, ROOT / "bicep/main.bicep", template)
        for active in (False, True):
            plan = snapshot(
                cli,
                template,
                {**inputs, "enableRule": active},
                "enabled" if active else "manual",
                tenant_id="00000000-0000-0000-0000-000000000002",
            )
            rows = plan["predictedResources"]

            def single(kind):
                (result,) = [r for r in rows if r["type"].lower() == kind]
                return result

            connection = single("microsoft.web/connections")["properties"]
            assert connection["parameterValueType"] == "Alternative" and connection[
                "api"
            ]["id"].endswith("/managedApis/azuresentinel")
            rule = single("microsoft.securityinsights/automationrules")["properties"]
            assert (
                rule["triggeringLogic"]["isEnabled"] == active
                and rule["actions"][0]["actionType"] == "RunPlaybook"
            )
            assert rule["triggeringLogic"]["conditions"][0]["conditionProperties"] == {
                "propertyName": "IncidentTitle",
                "operator": "Equals",
                "propertyValues": ["Approved pilot access drill"],
            }
            app = single("microsoft.logic/workflows")
            w = app["properties"]["definition"]
            assert app["identity"]["type"] == "SystemAssigned"
            assert (
                w["triggers"]["Sentinel_incident"]["inputs"]["path"]
                == "/incident-creation"
            )
            params = w["actions"]["Start_response"]["inputs"]["body"]["properties"][
                "parameters"
            ]
            assert (
                params["IncidentId"] == "@triggerBody()?['object']?['id']"
                and params["SubjectId"] == "@parameters('subjectId')"
            )
            published = single("microsoft.automation/automationaccounts/runbooks")[
                "properties"
            ]["publishContentLink"]
            assert (
                published["uri"] == release["uri"]
                and published["contentHash"]["value"] == release["sha256"]
            )
            grants = [
                r
                for r in rows
                if r["type"].lower() == "microsoft.authorization/roleassignments"
            ]
            assert len(grants) == 9
            (group,) = [
                r for r in grants if r["properties"]["principalType"] == "Group"
            ]
            assert (
                group["properties"]["principalId"] == inputs["approverGroupId"]
                and "/containers/approvals/" in group["id"].lower()
            )
            (app_grant,) = [
                r
                for r in grants
                if r["properties"]["principalId"] == inputs["applicationIdentityId"]
            ]
            assert "/containers/blocks/" in app_grant["id"].lower() and app_grant[
                "properties"
            ]["roleDefinitionId"].endswith("2a2b9908-6ea1-4ae2-8e65-a410df84e7d1")
        try:
            snapshot(
                cli,
                template,
                dict(inputs, approverGroupId=inputs["subjectId"]),
                "invalid",
                tenant_id="00000000-0000-0000-0000-000000000002",
            )
        except (ValueError, RuntimeError) as error:
            assert "Separate the pilot" in str(error), error
        else:
            raise AssertionError("Accepted a pilot account as its own approver.")
    print("Manual, automatic and rejected Sentinel deployment profiles passed.")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--bicep", default="bicep")
    check(p.parse_args().bicep)
