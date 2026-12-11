"""Evaluate the private inference extension on the supplied AKS cluster."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--bicep", default="bicep")
    bicep = cli.parse_args().bicep
    root = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        subprocess.run([bicep, "build", str(root / "bicep/online-inference.bicep"), "--outfile", str(folder / "router.json")], check=True)
        params = folder / "router.bicepparam"
        params.write_text("using './router.json'\nparam clusterName = 'aks-stage'\nparam privateFqdn = 'score.stage.example.org'\nparam certificateName = 'inference-tls'\n")
        subprocess.run([bicep, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                        "--resource-group", "rg-stage", "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
        data = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        assert not data["diagnostics"], data["diagnostics"]
        router, = data["predictedResources"]
        assert "/managedClusters/aks-stage/" in router["id"]
        assert router["properties"]["extensionType"] == "Microsoft.AzureML.Kubernetes"
        assert router["properties"]["configurationSettings"] == {
            "enableTraining": "False", "enableInference": "True", "inferenceRouterServiceType": "loadBalancer",
            "internalLoadBalancerProvider": "azure", "allowInsecureConnections": "False",
            "sslSecret": "inference-tls", "sslCname": "score.stage.example.org"}
        print("Private AKS HTTPS inference router passed")


if __name__ == "__main__":
    main()
