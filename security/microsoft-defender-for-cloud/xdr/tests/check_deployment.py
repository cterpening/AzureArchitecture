"""Evaluate the portal-managed and manual connector paths on a single Sentinel workspace."""

import argparse
from pathlib import Path
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[2] / "scripts/avm-bicep-batches"))
from check import build, snapshot


def check(cli):
    base = {
        "workspaceName": "pilot",
        "analystGroupId": "00000000-0000-0000-0000-000000000004",
    }
    with tempfile.TemporaryDirectory() as scratch:
        template = Path(scratch) / "connectors.json"
        build(cli, ROOT / "bicep/main.bicep", template)
        for name, values in (
            ("managed", base),
            (
                "manual",
                dict(
                    base,
                    portal="azure-portal",
                    installXdr=True,
                    installCloud=True,
                    cloudSubscriptionId="00000000-0000-0000-0000-000000000002",
                ),
            ),
        ):
            plan = snapshot(
                cli,
                template,
                values,
                name,
                tenant_id="00000000-0000-0000-0000-000000000001",
            )
            rows = plan["predictedResources"]
            connectors = {
                r["kind"]: r["properties"]
                for r in rows
                if r["type"].lower() == "microsoft.securityinsights/dataconnectors"
            }
            (search,) = [r for r in rows if r["name"].endswith("xdr-case-membership")]
            assert (
                "let incidentId = CaseNumber;" in search["properties"]["query"]
                and search["properties"]["functionParameters"] == "CaseNumber:string"
            )
            (grant,) = [
                r
                for r in rows
                if r["type"].lower() == "microsoft.authorization/roleassignments"
            ]
            assert (
                "/workspaces/pilot/" in grant["id"].lower()
                and grant["properties"]["principalId"] == values["analystGroupId"]
            )
            if name == "managed":
                assert not connectors
            else:
                assert connectors["MicrosoftThreatProtection"] == {
                    "tenantId": "00000000-0000-0000-0000-000000000001",
                    "dataTypes": {"incidents": {"state": "Enabled"}},
                }
                assert (
                    connectors["AzureSecurityCenter"]["subscriptionId"]
                    == "00000000-0000-0000-0000-000000000002"
                )
        try:
            snapshot(
                cli,
                template,
                dict(base, installXdr=True),
                "duplicate",
                tenant_id="00000000-0000-0000-0000-000000000001",
            )
        except (RuntimeError, ValueError) as error:
            assert "Defender portal manages" in str(error), error
        else:
            raise AssertionError("Accepted a duplicate XDR connector")
    print("Three workspace implementation profiles passed.")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--bicep", default="bicep")
    check(p.parse_args().bicep)
