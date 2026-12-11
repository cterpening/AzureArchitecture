"""Exercise the content stack with nonempty native and AVM Bicep parameters."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[3]


def check(cli, variant, mapping):
    with tempfile.TemporaryDirectory() as temp:
        folder = Path(temp)
        inputs = folder / "content.bicepparam"
        subprocess.run([cli, "build", str(ROOT / variant / "main.bicep"), "--outfile", str(folder / "main.json")], check=True)
        inputs.write_text("using './main.json'\nparam contentFoundryAccount = 'catalog-foundry'\nparam workload = 'imgcatalog'\n"
                          + ("param contentMappingDeployment = 'intake-model'\n" if mapping else ""))
        subprocess.run([cli, "snapshot", str(inputs), "--mode", "overwrite", "--location", "eastus2",
                        "--resource-group", "rg-content", "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
        snap = json.loads(inputs.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        assert not snap["diagnostics"], snap["diagnostics"]
        resources = snap["predictedResources"]
        site = next(r for r in resources if r["type"].lower() == "microsoft.web/sites")
        assert site["properties"]["functionAppConfig"]["runtime"] == {"name": "python", "version": "3.12"}
        settings = {p["name"]: p["value"] for p in site["properties"]["siteConfig"]["appSettings"]}
        assert settings["CONTENT_FOUNDRY_URL"] == "https://catalog-foundry.cognitiveservices.azure.com"
        assert settings["CONTENT_TOPIC"].endswith("/storageAccounts/stfleximgcatalogdev")
        assert settings["CONTENT_COSMOS_URL"].endswith("stfleximgcatalogdev-cu.documents.azure.com:443/")
        sub = next(r for r in resources if r["type"].lower().endswith("/eventsubscriptions"))
        assert sub["properties"]["filter"]["includedEventTypes"] == ["Microsoft.Storage.BlobCreated"]
        assert sub["properties"]["deliveryWithResourceIdentity"]["destination"]["properties"]["queueName"] == "content-events"
        catalog = next(r for r in resources if r["type"].lower().endswith("/sqldatabases/containers"))
        assert catalog["properties"]["resource"]["partitionKey"]["paths"] == ["/id"]
        assert ("CONTENT_MAPPING_DEPLOYMENT" in settings) == mapping
        artifacts = [r for r in resources if r["id"].endswith("/content-results")]
        assert len(artifacts) == int(mapping)
        if mapping:
            assert artifacts[0]["properties"]["publicAccess"] == "None"
            assert settings["CONTENT_MAPPING_DEPLOYMENT"] == "intake-model"
            assert any(r.get("properties", {}).get("roleDefinitionId", "").endswith("5e0bd9bd-7b93-4f28-af87-19fc36ad61bd") for r in resources)
        print(f"{variant} mapping={mapping}: content infrastructure passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    for variant in ("bicep", "AVM_Bicep"):
        for mapping in (False, True):
            check(args.bicep, variant, mapping)
