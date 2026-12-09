"""Confirm that staging and production AKS kubelets can pull from their own ACR."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


def main(bicep):
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        for path in (Path(__file__).resolve().parents[1] / "bicep").glob("*.bicep"):
            shutil.copy(path, folder)
        targets = {env: {"subscriptionId": "00000000-0000-4000-8000-000000000001", "resourceGroup": "rg-acr",
                        "registry": env + "registry", "kubeletPrincipalId": f"00000000-0000-4000-8000-00000000000{n}"}
                   for n, env in enumerate(["staging", "production"], 2)}
        (folder / "targets.json").write_text(json.dumps(targets))
        param = folder / "case.bicepparam"
        param.write_text("using './main.bicep'\nparam targets = loadJsonContent('./targets.json')\n")
        subprocess.run([bicep, "snapshot", str(param), "--mode", "overwrite", "--location", "eastus",
                        "--subscription-id", targets["staging"]["subscriptionId"]], check=True)
        plan = json.loads(param.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        assert not plan["diagnostics"] and len(plan["predictedResources"]) == 2
        for target in targets.values():
            grant, = [r for r in plan["predictedResources"] if target["registry"] + "/" in r["id"]]
            assert grant["properties"]["principalId"] == target["kubeletPrincipalId"]
            assert grant["properties"]["roleDefinitionId"].endswith("7f951dda-4ed3-4680-a7ca-43fe172d538d")
    print("Staging and production ACR pull assignment snapshots passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
