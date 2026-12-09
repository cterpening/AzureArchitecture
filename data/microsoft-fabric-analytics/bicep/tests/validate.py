"""Compile and evaluate the Fabric capacity and trusted workspace access configurations."""
import argparse
from copy import deepcopy
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

BICEP = Path(__file__).resolve().parents[1]
TENANT = "00000000-0000-0000-0000-000000000001"
SUB = "00000000-0000-0000-0000-000000000044"
WORKSPACE = "00000000-0000-0000-0000-000000000011"
IDENTITY = "00000000-0000-0000-0000-000000000022"
GROUP = "00000000-0000-0000-0000-000000000033"


def check_product(resources):
    account, = [r for r in resources if r["name"] == "meshproductexample"]
    props = account["properties"]
    subnet = f"/subscriptions/{SUB}/resourceGroups/rg-publisher/providers/Microsoft.Network/virtualNetworks/publisher/subnets/ingestion"
    assert props["networkAcls"] == {
        "defaultAction": "Deny", "bypass": "None",
        "virtualNetworkRules": [{"id": subnet, "action": "Allow"}],
        "resourceAccessRules": [{"tenantId": TENANT, "resourceId": "/subscriptions/00000000-0000-0000-0000-000000000000"
                                 f"/resourcegroups/Fabric/providers/Microsoft.Fabric/workspaces/{WORKSPACE}"}]}
    assert props["isHnsEnabled"] and props["supportsHttpsTrafficOnly"]
    assert not props["allowBlobPublicAccess"] and not props["allowSharedKeyAccess"]
    container, = [r for r in resources if r["type"] == "Microsoft.Storage/storageAccounts/blobServices/containers"]
    assert container["id"] == account["id"] + "/blobServices/default/containers/published"
    assert container["properties"]["publicAccess"] == "None"
    grants = {(r["properties"]["principalId"], r["properties"]["principalType"],
               r["properties"]["roleDefinitionId"].split("/")[-1], r["id"].split("/providers/Microsoft.Authorization/")[0])
              for r in resources if r["type"] == "Microsoft.Authorization/roleAssignments"}
    assert grants == {
        (GROUP, "Group", "ba92f5b4-2d11-453d-a403-e96b0029c9fe", container["id"]),
        (IDENTITY, "ServicePrincipal", "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1", container["id"]),
        (IDENTITY, "ServicePrincipal", "db58b8e5-c6ad-4a2a-8342-4190687cbf4a", account["id"])}
    audit, = [r for r in resources if r["type"] == "Microsoft.Insights/diagnosticSettings"]
    assert audit["id"].startswith(account["id"] + "/blobServices/default/providers/")
    assert {log["category"] for log in audit["properties"]["logs"] if log["enabled"]} == {"StorageRead", "StorageWrite", "StorageDelete"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        for source in BICEP.glob("*.bicep"):
            shutil.copyfile(source, root / source.name)
        def snapshot(name, contents):
            path = root / (name + ".bicepparam")
            path.write_text(contents, encoding="utf-8")
            subprocess.run([args.bicep, "build-params", str(path), "--outfile", str(root / (name + ".json"))], check=True)
            subprocess.run([args.bicep, "snapshot", str(path), "--mode", "overwrite", "--location", "eastus2",
                            "--resource-group", "rg-fabric-test", "--subscription-id", SUB, "--tenant-id", TENANT], check=True)
            snap = json.loads(path.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snap["diagnostics"], snap["diagnostics"]
            return snap["predictedResources"]

        baseline = snapshot("baseline", "using 'main.bicep'\nparam projectName = 'meshdemo'\nparam resourceSuffix = 'sample'\n")
        capacity, = [r for r in baseline if r["type"] == "Microsoft.Fabric/capacities"]
        assert capacity["name"] == "fabricmeshdemodevsample" and capacity["sku"]["name"] == "F2"
        assert len([r for r in baseline if r["type"] == "Microsoft.Storage/storageAccounts"]) == 1
        assert not any(r["type"] == "Microsoft.Authorization/roleAssignments" for r in baseline)

        product = snapshot("product", (BICEP / "federated-example.bicepparam").read_text(encoding="utf-8"))
        assert not any(r["type"] == "Microsoft.Fabric/capacities" for r in product)
        check_product(product)
        broadened = deepcopy(product)
        account, = [r for r in broadened if r["name"] == "meshproductexample"]
        account["properties"]["networkAcls"]["bypass"] = "AzureServices"
        try:
            check_product(broadened)
        except AssertionError:
            pass
        else:
            raise AssertionError("The trusted-workspace check accepted a tenant-wide storage exception.")
    print("Two Bicep snapshots, parameter builds and the storage firewall negative control passed.")


if __name__ == "__main__":
    main()
