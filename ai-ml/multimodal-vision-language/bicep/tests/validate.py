"""Check model selection and client deployment names for both Bicep implementations."""

import argparse
from pathlib import Path
import sys
import tempfile

STARTER = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(STARTER.parents[1] / "scripts" / "avm-bicep-batches"))
from check import build, snapshot


def check_deployment(cli, arm, label, inputs, expected_model, expected_version, expected_alias):
    result = snapshot(cli, arm, {"projectName": "visiontest", **inputs}, label)
    resources = result["predictedResources"]
    account, = [row for row in resources if row.get("kind") == "OpenAI"]
    deployment, = [row for row in resources if row["type"] == "Microsoft.CognitiveServices/accounts/deployments"]
    assert account["location"] == "eastus", account
    assert deployment["id"] == f"{account['id']}/deployments/{expected_alias}", deployment
    assert deployment["sku"] == {"name": "Standard", "capacity": 10}, deployment
    assert deployment["properties"]["model"] == {
        "format": "OpenAI", "name": expected_model, "version": expected_version,
    }, deployment
    assert result["outputs"]["openAiDeploymentName"] == expected_alias, result["outputs"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    previous = {"modelName": "gpt-4o", "modelVersion": "2024-11-20"}
    with tempfile.TemporaryDirectory() as work:
        for variant in ("bicep", "AVM_Bicep"):
            arm = Path(work) / f"{variant}.json"
            build(cli, STARTER / variant / "main.bicep", arm)
            check_deployment(cli, arm, "defaults", {}, "gpt-5.1", "2025-11-13", "gpt-4o")
            check_deployment(cli, arm, "previous", previous, "gpt-4o", "2024-11-20", "gpt-4o")
            check_deployment(cli, arm, "custom-name", {**previous, "deploymentName": "vision-chat"},
                             "gpt-4o", "2024-11-20", "vision-chat")
            print(f"{variant}: suggested default, previous model pin, and custom deployment name passed.")


if __name__ == "__main__":
    main()
