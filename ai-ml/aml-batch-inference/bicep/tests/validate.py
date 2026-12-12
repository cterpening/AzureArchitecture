"""Verify the optional deployment gate and evaluate its two storage grants."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]


def main(cli):
    result = subprocess.run([cli, "build", str(ROOT / "main.bicep"), "--stdout"],
                            capture_output=True, text=True, check=True)
    assert not result.stderr.strip(), result.stderr
    arm = json.loads(result.stdout)
    assert arm["parameters"]["enableOrderForecast"]["defaultValue"] is False
    resources = arm["resources"]
    if isinstance(resources, dict):
        resources = resources.values()
    module, = [r for r in resources if r.get("name") == "order-forecast-stores"]
    assert module["condition"] == "[parameters('enableOrderForecast')]"
    assert "principalId" in module["properties"]["parameters"]["computePrincipalId"]["value"]
    video, = [r for r in resources if r.get("name") == "video-analysis-stores"]
    assert arm["parameters"]["enableVideoAnalysis"]["defaultValue"] is False
    assert video["condition"] == "[parameters('enableVideoAnalysis')]"
    video_params = video["properties"]["parameters"]
    assert video_params["sourceName"]["value"] == "videosource" and video_params["resultsName"]["value"] == "videoresults"
    assert video_params["computePrincipalId"] == module["properties"]["parameters"]["computePrincipalId"]
    for source_name, results_name in (("ordersource", "orderresults"), ("videosource", "videoresults")):
        check_stores(cli, source_name, results_name)
    print("Both private input/output datastore pairs and scoped compute roles passed.")


def check_stores(cli, source_name, results_name):
    principal = "00000000-0000-0000-0000-000000000002"
    with TemporaryDirectory() as tmp:
        root = Path(tmp)
        shutil.copyfile(ROOT / "forecast-stores.bicep", root / "forecast-stores.bicep")
        case = root / "case.bicepparam"
        case.write_text("using './forecast-stores.bicep'\nparam workspaceName = 'aml-demo'\n"
                        "param storageName = 'stordersdemo'\n"
                        f"param computePrincipalId = '{principal}'\nparam sourceName = '{source_name}'\nparam resultsName = '{results_name}'\n", encoding="utf-8")
        subprocess.run([cli, "snapshot", str(case), "--mode", "overwrite", "--resource-group", "demo",
                        "--subscription-id", "00000000-0000-0000-0000-000000000001", "--location", "eastus"],
                       capture_output=True, text=True, check=True)
        snap = json.loads((root / "case.snapshot.json").read_text(encoding="utf-8-sig"))
    assert not snap["diagnostics"], snap["diagnostics"]
    rows = snap["predictedResources"]
    assert len(rows) == 6
    for name, role in ((source_name, "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1"),
                       (results_name, "ba92f5b4-2d11-453d-a403-e96b0029c9fe")):
        container, = [r for r in rows if r["id"].endswith("/containers/" + name)]
        assert container["properties"]["publicAccess"] == "None"
        store, = [r for r in rows if r["id"].endswith("/datastores/" + name)]
        props = store["properties"]
        assert props["datastoreType"] == "AzureDataLakeGen2" and props["filesystem"] == name
        assert props["credentials"] == {"credentialsType": "None"}
        grant, = [r for r in rows if r["id"].startswith(container["id"] + "/providers/")]
        assert grant["properties"]["principalId"] == principal
        assert grant["properties"]["roleDefinitionId"].endswith("/" + role)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
