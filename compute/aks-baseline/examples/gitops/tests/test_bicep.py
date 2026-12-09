"""Evaluate both namespace-scoped Flux configurations for an existing AKS cluster."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


def main(binary):
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp)
        shutil.copy(Path(__file__).resolve().parents[1] / "bicep/main.bicep", directory)
        param = directory / "fixture.bicepparam"
        param.write_text("using './main.bicep'\nparam clusterName = 'test-aks'\n"
                         "param repositoryUrl = 'https://example.org/platform/config.git'\nparam sourceSecretName = 'git-auth'\n")
        subprocess.run([binary, "snapshot", str(param), "--mode", "overwrite", "--resource-group", "rg-aks",
                        "--subscription-id", "00000000-0000-4000-8000-000000000001"], check=True)
        result = json.loads(param.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        assert not result["diagnostics"], result["diagnostics"]
        extension, = [r for r in result["predictedResources"] if r["type"].endswith("/extensions")]
        assert extension["properties"]["extensionType"] == "microsoft.flux"
        workloads = [r for r in result["predictedResources"] if r["type"].endswith("/fluxConfigurations")]
        assert len(workloads) == 2
        for resource in workloads:
            props = resource["properties"]
            assert "/managedClusters/test-aks/" in resource["id"]
            assert props["scope"] == "namespace" and props["namespace"] == resource["name"]
            assert props["gitRepository"]["localAuthRef"] == "git-auth"
            assert props["gitRepository"]["repositoryRef"]["branch"] == "main"
            config = props["kustomizations"]["workload"]
            assert config["prune"] and config["path"].endswith("/" + resource["name"].removeprefix("delivery-"))
    print("AKS managed Flux extension and both namespace-scoped configurations passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
