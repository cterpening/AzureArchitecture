"""Compile the host template locally and check its public deployment contract."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def verify(template):
    parameters = template["parameters"]
    resources = {item["type"].lower(): item for item in template["resources"]}
    outputs = template["outputs"]
    assert set(outputs) == {
        "resourceGroupName", "staticWebAppName", "staticWebAppUrl", "staticWebAppId",
        "applicationInsightsInstrumentationKey", "applicationInsightsConnectionString",
    }
    assert "listsecrets(" not in json.dumps(template).lower()
    assert parameters["swaLocation"]["defaultValue"] == "eastus2"
    assert parameters["skuTier"]["defaultValue"] == "Free"
    assert parameters["skuSize"]["defaultValue"] == "Free"
    assert parameters["customDomain"]["defaultValue"] == ""
    assert parameters["enableApplicationInsights"]["defaultValue"] is False
    assert set(resources) == {
        "microsoft.web/staticsites", "microsoft.web/staticsites/customdomains",
        "microsoft.operationalinsights/workspaces", "microsoft.insights/components",
    }
    host = resources["microsoft.web/staticsites"]
    assert host["properties"]["buildProperties"]["skipGithubActionWorkflowGeneration"] is True
    domain = resources["microsoft.web/staticsites/customdomains"]
    assert "customDomain" in domain["condition"]
    assert any("Microsoft.Web/staticSites" in x for x in domain["dependsOn"])
    for i in ("microsoft.operationalinsights/workspaces", "microsoft.insights/components"):
        assert resources[i]["condition"] == "[parameters('enableApplicationInsights')]"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        source = Path(__file__).resolve().parents[1] / "main.bicep"
        output = Path(tmp) / "template.json"
        subprocess.run(
            [args.bicep, "build", str(source), "--no-restore", "--outfile", str(output)],
            check=True,
        )
        verify(json.loads(output.read_text(encoding="utf-8-sig")))
    print("Bicep Static Web Apps host checks passed.")


if __name__ == "__main__":
    main()
