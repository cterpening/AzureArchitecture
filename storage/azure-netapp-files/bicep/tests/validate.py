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
    module, = [r for r in resources if r["type"].lower() == "microsoft.resources/deployments"
               and "parameters('objectBucket')" in r.get("condition", "")]
    assert "parameters('objectBucket')" in module["condition"]
    assert module.get("dependsOn"), "Bucket creation must follow the volume."
    examples = {name: (ROOT / filename).read_text() for name, filename in
                [("prepare", "producer-export-example.bicepparam"), ("publish", "object-bucket-example.bicepparam")]}
    snapshot_args = ["--mode", "overwrite", "--resource-group", "rg-test",
                     "--subscription-id", "00000000-0000-0000-0000-000000000001", "--location", "eastus2"]
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp)
        for source in ROOT.glob("*.bicep"):
            shutil.copy(source, path)
        for name, params in [("baseline", "using './main.bicep'"), *examples.items()]:
            case = path / f"{name}.bicepparam"
            case.write_text(params)
            run(cli, "build-params", case, "--stdout")
            run(cli, "snapshot", case, *snapshot_args)
            data = json.loads(case.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not data["diagnostics"], data["diagnostics"]
            volume, = [r for r in data["predictedResources"] if r["type"].endswith("/volumes")]
            buckets = [r for r in data["predictedResources"] if r["type"].endswith("/buckets")]
            if name == "baseline":
                assert "exportPolicy" not in volume["properties"] and not buckets
                continue
            assert volume["properties"]["exportPolicy"]["rules"] == [{
                "ruleIndex": 1, "allowedClients": "10.10.2.15/32", "nfsv3": True,
                "unixReadWrite": True, "unixReadOnly": False, "hasRootAccess": name == "prepare"}]
            if name == "prepare":
                assert not buckets
            else:
                bucket, = buckets
                assert bucket["id"] == volume["id"] + "/buckets/published-files"
                verify(bucket)
                bucket["properties"]["permissions"] = "ReadWrite"
                try:
                    verify(bucket)
                except AssertionError:
                    pass
                else:
                    raise AssertionError("The checker accepted a writable bucket.")

        group = "param producerExport = { clientCidr: '10.10.2.15/32' }"
        for replacement, error in [
            ("", "Specify producerExport"),
            (group.replace("10.10.2.15/32", "0.0.0.0/0"), "nonzero prefix"),
            (group.replace(" }", ", bootstrapRoot: true }"), "Bootstrap root requires"),
        ]:
            case = path / "invalid.bicepparam"
            assert group in examples["publish"]
            case.write_text(examples["publish"].replace(group, replacement))
            result = subprocess.run([cli, "snapshot", str(case), *snapshot_args], capture_output=True, text=True)
            assert result.returncode != 0 and error in result.stderr + result.stdout, result
    print("Baseline, producer bootstrap and published snapshots and negative export controls passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
