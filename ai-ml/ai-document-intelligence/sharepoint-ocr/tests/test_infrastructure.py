"""Evaluate the opt-in HTTP worker and the connector's Cognitive Services scope across both Bicep roots."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    root = Path(__file__).resolve().parents[2]
    reader = "00000000-0000-0000-0000-000000000014"
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        for variant in ["bicep", "AVM_Bicep"]:
            subprocess.run([cli, "build", str(root / variant / "main.bicep"), "--outfile", str(folder / "root.json")], check=True)
            params = folder / "object.bicepparam"
            params.write_text("using './root.json'\nparam projectName = 'forms'\nparam objectOcr = { documentReaderId: '" + reader + "' }\n")
            subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2", "--resource-group", "rg-ocr",
                            "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
            data = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not data["diagnostics"], data["diagnostics"]
            resources = data["predictedResources"]
            app = next(r for r in resources if r["type"].lower() == "microsoft.web/sites" and "/fn-obj-" in r["id"])
            assert app["properties"]["httpsOnly"] and app["properties"]["siteConfig"]["linuxFxVersion"] == "Python|3.12"
            target = next(r for r in resources if r["type"].lower() == "microsoft.cognitiveservices/accounts")
            grant = next(r for r in resources if r["type"].lower().endswith("/roleassignments") and r["properties"]["principalId"] == reader)
            assert grant["id"].startswith(target["id"] + "/")
            assert grant["properties"]["roleDefinitionId"].endswith("a97b65f3-24c7-4388-baec-2e87135dc908")
            print(variant, "matched Function host and account-scoped Document Intelligence reader")


if __name__ == "__main__":
    main()
