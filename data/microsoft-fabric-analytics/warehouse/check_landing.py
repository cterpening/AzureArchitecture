"""Verify the warehouse input container, grants and exported contract in both Bicep variants."""
import argparse
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[1] / "scripts" / "avm-bicep-batches"))
from check import build, snapshot


def verify(cli):
    workspace = "00000000-0000-0000-0000-000000000011"
    reader, writer = workspace[:-2] + "22", workspace[:-2] + "33"
    sub = "00000000-0000-0000-0000-000000000001"
    product = dict(storageAccountName="warehouseingest", workspaceId=workspace, identityPrincipalId=reader, producerGroupId=writer,
                   publisherSubnetId=f"/subscriptions/{sub}/resourceGroups/dw/providers/Microsoft.Network/virtualNetworks/vnet/subnets/publish")
    with TemporaryDirectory() as temp:
        for variant in ("bicep", "AVM_Bicep"):
            target = Path(temp) / (variant + ".json")
            build(cli, ROOT / variant / "main.bicep", target)
            for enabled in (False, True):
                params = dict(projectName="waretest", resourceSuffix="ware01", deployFabricCapacity=False,
                              federatedProduct={**product, "warehouseIngest": enabled})
                plan = snapshot(cli, target, params, variant + str(enabled), tenant_id=sub)
                rows = [r for r in plan["predictedResources"] if "/containers/warehouse-ingest" in r["id"]]
                if not enabled:
                    assert rows == []
                    continue
                landing, = [r for r in rows if r["type"].endswith("/containers")]
                assert landing["properties"]["publicAccess"] == "None"
                assert {(r["properties"]["principalId"], r["properties"]["roleDefinitionId"].split("/")[-1]) for r in rows
                        if r["type"].lower().endswith("/roleassignments")} == {
                            (reader, "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1"), (writer, "ba92f5b4-2d11-453d-a403-e96b0029c9fe")}
                account, = [r for r in plan["predictedResources"] if r["name"] == product["storageAccountName"]]
                rules = account["properties"]["networkAcls"]
                assert rules["defaultAction"] == "Deny" and rules["resourceAccessRules"][0]["resourceId"].endswith(workspace)
                contract = plan["outputs"]["warehouseContract"]
                # The snapshot engine leaves the ARM environment's storage suffix symbolic.
                assert workspace in str(contract) and reader in str(contract)
                assert ("https://warehouseingest.dfs.core.windows.net/warehouse-ingest" in str(contract) or
                        "format('https://{0}.dfs.{1}/warehouse-ingest', 'warehouseingest', environment().suffixes.storage)" in str(contract))


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("--bicep", default="bicep")
    verify(cli.parse_args().bicep)
    print("Both Bicep variants passed all four warehouse source scenarios.")
