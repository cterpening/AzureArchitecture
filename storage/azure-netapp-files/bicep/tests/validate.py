"""Evaluate the baseline and read-only volume bucket using Bicep snapshots."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def run(cli, *args):
    result = subprocess.run([cli, *map(str, args)], capture_output=True, text=True, check=True)
    if result.stderr.strip():
        raise AssertionError(result.stderr)
    return result.stdout


def verify(bucket):
    p = bucket["properties"]
    assert p["permissions"] == "ReadOnly"
    assert p["path"] == "/published"
    assert p["fileSystemUser"] == {"nfsUser": {"userId": 1500, "groupId": 1501}}
    assert p["server"] == {"fqdn": "objects.example.test", "onCertificateConflictAction": "Fail"}
    assert p["akvDetails"] == {
        "certificateAkvDetails": {"certificateKeyVaultUri": "https://cert-example.vault.azure.net", "certificateName": "netapp-server"},
        "credentialsAkvDetails": {"credentialsKeyVaultUri": "https://s3-example.vault.azure.net", "secretName": "published-bucket"},
    }


def main(cli):
    template = json.loads(run(cli, "build", ROOT / "main.bicep", "--stdout"))
    resources = template["resources"]
    if isinstance(resources, dict):
        resources = resources.values()
    module, = [r for r in resources if r["type"].lower() == "microsoft.resources/deployments"]
    assert "parameters('objectBucket')" in module["condition"]
    assert module.get("dependsOn"), "Bucket creation must follow the volume."
    sample = json.loads(run(cli, "build-params", ROOT / "object-bucket-example.bicepparam", "--stdout"))
    # build-params wraps the ARM parameters in the CLI's JSON output.
    if "parametersJson" in sample:
        sample = json.loads(sample["parametersJson"])
    settings = sample["parameters"]["objectBucket"]["value"]
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp)
        shutil.copy(ROOT / "object-bucket.bicep", path)
        (path / "settings.json").write_text(json.dumps(settings))
        params = path / "case.bicepparam"
        params.write_text("using './object-bucket.bicep'\nparam settings = loadJsonContent('./settings.json')\n"
                          "param accountName = 'acct'\nparam poolName = 'pool'\nparam volumeName = 'source'\n")
        run(cli, "snapshot", params, "--mode", "overwrite", "--resource-group", "rg-test",
            "--subscription-id", "00000000-0000-0000-0000-000000000001", "--location", "eastus2")
        data = json.loads((path / "case.snapshot.json").read_text())
    assert not data["diagnostics"], data["diagnostics"]
    bucket, = data["predictedResources"]
    assert bucket["id"].endswith("/netAppAccounts/acct/capacityPools/pool/volumes/source/buckets/published-files")
    verify(bucket)
    bucket["properties"]["permissions"] = "ReadWrite"
    try:
        verify(bucket)
    except AssertionError:
        print("Baseline gate, compiled sample, read-only snapshot and writable-bucket negative control passed.")
    else:
        raise AssertionError("The checker accepted a writable bucket.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
