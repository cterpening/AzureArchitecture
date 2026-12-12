"""Verify the certificate grant on a single secret and the staging/production release graph."""
import argparse
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import yaml

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0,str(ROOT.parents[1] / "scripts" / "avm-bicep-batches"))
from check import build, snapshot


def check(cli):
    principal = "00000000-0000-0000-0000-000000000009"
    settings = {"secretName":"teams-policy-cert","principalId":principal}
    with TemporaryDirectory() as tmp:
        for variant in ("bicep","AVM_Bicep"):
            arm = Path(tmp) / (variant + ".json")
            build(cli,ROOT / variant / "main.bicep",arm)
            for enabled in (False,True):
                params = {"projectName":"mfpilot","sqlAdminPassword":"Fixture-Only123!"}
                if enabled:
                    params["m365CertificateReader"] = settings
                resources = snapshot(cli,arm,params,variant+str(enabled),tenant_id=principal)["predictedResources"]
                grants = [r for r in resources if r["type"].lower() == "microsoft.authorization/roleassignments" and
                          r["properties"].get("principalId") == principal]
                if enabled:
                    grant, = grants
                    assert "/secrets/teams-policy-cert" in (grant["id"] + str(grant.get("scope",""))).lower()
                    assert grant["properties"]["roleDefinitionId"].endswith("4633458b-17de-408a-b874-0445c86b69e6")
                else:
                    assert not grants
    pipeline = yaml.safe_load((HERE / "azure-pipelines.yml").read_text())
    template = yaml.safe_load((HERE / "promote-stage.yml").read_text())["stages"][0]
    validate, staging, production = pipeline["stages"]
    assert validate["stage"] == "Validate"
    assert staging["parameters"]["dependsOn"] == "Validate" and production["parameters"]["dependsOn"] == "Staging"
    for key in ("environment","variableGroup","serviceConnection"):
        assert staging["parameters"][key] != production["parameters"][key]
    assert "refs/heads/main" in template["condition"] and "PullRequest" in template["condition"]
    steps = template["jobs"][0]["strategy"]["runOnce"]["deploy"]["steps"]
    assert any(step.get("download") == "current" and step["artifact"] == "policy" for step in steps)
    assert steps[-1]["inputs"]["pwsh"] is False


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--bicep",default="bicep")
    check(cli.parse_args().bicep)
    print("Four Bicep secret-grant profiles and the pipeline release graph passed.")
