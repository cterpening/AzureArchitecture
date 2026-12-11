"""Check the recovery variant on both Bicep entry points."""
import argparse
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[1] / "scripts" / "avm-bicep-batches"))
from check import build, snapshot


def verify(cli):
    ws = "00000000-0000-0000-0000-000000000011"
    writer, reader, tenant = ws[:-2] + "55", ws[:-2] + "66", ws[:-2] + "01"
    product = dict(workspaceId=ws, identityPrincipalId=ws[:-2] + "22", producerGroupId=ws[:-2] + "33",
                   storageAccountName="secondaryfabric",
                   publisherSubnetId=f"/subscriptions/{tenant}/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet/subnets/dr")
    with TemporaryDirectory() as tmp:
        for variant in ("bicep", "AVM_Bicep"):
            arm = Path(tmp) / (variant + ".json")
            build(cli, ROOT / variant / "main.bicep", arm)
            for enabled in (False, True):
                props = {"recoveryArchive": dict(writerObjectId=writer, readerObjectId=reader, retentionDays=35)} if enabled else {}
                params = dict(projectName="drsample", resourceSuffix="drtest", deployFabricCapacity=False, location="westus2",
                              federatedProduct={**product, **props})
                plan = snapshot(cli, arm, params, variant + str(enabled), tenant_id=tenant)
                rows = [r for r in plan["predictedResources"] if "/containers/recovery-checkpoints" in r["id"]]
                contract = plan["outputs"]["recoveryContract"]
                if not enabled:
                    assert not rows and not contract
                    continue
                container, = [r for r in rows if r["type"].endswith("/containers")]
                assert container["properties"]["publicAccess"] == "None"
                policy, = [r for r in rows if r["type"].endswith("/immutabilityPolicies")]
                assert policy["properties"]["immutabilityPeriodSinceCreationInDays"] == 35
                grants = {(r["properties"]["principalId"],r["properties"]["roleDefinitionId"].split("/")[-1]) for r in rows
                          if r["type"].lower().endswith("roleassignments")}
                assert grants == {(reader,"2a2b9908-6ea1-4ae2-8e65-a410df84e7d1"), (writer,"ba92f5b4-2d11-453d-a403-e96b0029c9fe")}
                assert ws in str(contract) and "westus2" in str(contract) and "recovery-checkpoints" in str(contract)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    verify(parser.parse_args().bicep)
    print("Both enabled and disabled archive profiles passed for both Bicep variants.")
