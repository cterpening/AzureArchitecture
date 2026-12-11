"""Verify the private SQL, federated identity and Kubernetes input contract."""
import argparse
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT.parents[1] / "scripts" / "avm-bicep-batches"))
sys.path.insert(0, str(ROOT / "mainframe-refactor"))
from check import build, snapshot
from render import manifest


def check(cli):
    tenant = "00000000-0000-0000-0000-000000000001"
    vnet = "/subscriptions/" + tenant + "/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/aks"
    issuer = "https://eastus.oic.prod-aks.azure.com/tenant/cluster/"
    settings = {"sqlServerName": "pricing-test", "sqlAdminUsername": "pricingadmin", "sqlAdminPassword": "Fixture-Only1!",
                "sqlAadAdminLogin": "dbadmin", "sqlAadAdminObjectId": tenant,
                "privateEndpointSubnetId": vnet + "/subnets/sql", "vnetId": vnet}
    with TemporaryDirectory() as tmp:
        for variant in ("bicep", "AVM_Bicep"):
            arm = Path(tmp) / (variant + ".json")
            build(cli, ROOT / variant / "main.bicep", arm)
            for active in (False, True):
                params = dict(settings, refactorOidcIssuer=issuer if active else "")
                plan = snapshot(cli, arm, params, variant + str(active), tenant_id=tenant)
                resources = plan["predictedResources"]
                creds = [r for r in resources if r["type"].lower().endswith("/federatedidentitycredentials")]
                assert bool(plan["outputs"]["refactorContract"]) == active
                if active:
                    cred, = creds
                    props = cred["properties"]
                    assert props["issuer"] == issuer and props["subject"] == "system:serviceaccount:refactor:pricing"
                    assert props["audiences"] == ["api://AzureADTokenExchange"]
                    assert any(r["type"].lower() == "microsoft.network/privateendpoints" for r in resources)
                else:
                    assert not creds
            try:
                snapshot(cli, arm, dict(settings, refactorOidcIssuer=issuer, enablePrivateEndpoint=False),
                         variant + "PublicSql", tenant_id=tenant)
            except RuntimeError as error:
                assert "private SQL subnet" in str(error)
            else:
                raise AssertionError("The profile accepted public SQL access")
    items = manifest({"sqlHost": "retail.database.windows.net", "database": "AppDatabase", "clientId": tenant},
                     "registry.example/pricing@sha256:" + "0" * 64, "frozen-input", "snapshot-1")["items"]
    _, sa, job = items
    pod = job["spec"]["template"]
    assert sa["metadata"]["name"] == pod["spec"]["serviceAccountName"] == "pricing"
    assert sa["metadata"]["namespace"] == job["metadata"]["namespace"] == "refactor"
    assert pod["metadata"]["labels"]["azure.workload.identity/use"] == "true"
    assert pod["spec"]["volumes"][0]["persistentVolumeClaim"] == {"claimName": "frozen-input", "readOnly": True}


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--bicep", default="bicep")
    check(cli.parse_args().bicep)
    print("Four profiles and the AKS workload contract passed.")
