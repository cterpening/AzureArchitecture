"""Inspect the emitted API imports, identity policies and container scopes in both Bicep roots."""
import argparse
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[1] / "scripts" / "avm-bicep-batches"))
from check import build, snapshot


def verify(cli):
    profile = dict(cosmosAccount="cosmos-test", apimService="apim-test",
                   catalogPrincipalId="00000000-0000-0000-0000-000000000003",
                   catalogHost="catalog.example.org", ordersHost="orders.example.org",
                   catalogAppId="00000000-0000-0000-0000-000000000004", ordersAppId="00000000-0000-0000-0000-000000000005")
    params = dict(sqlServerName="sql-test", sqlAdminUsername="testadmin", sqlAdminPassword="SyntheticOnly!1234",
                  sqlAadAdminLogin="db-admin@example.org", sqlAadAdminObjectId="00000000-0000-0000-0000-000000000002")
    with TemporaryDirectory() as temp:
        for variant in ("bicep", "AVM_Bicep"):
            arm = Path(temp) / (variant + ".json")
            build(cli, ROOT / variant / "main.bicep", arm)
            for enabled in (False, True):
                rendered = snapshot(cli, arm, {**params, **({"polyglot": profile} if enabled else {})}, variant + str(enabled))
                rows = {r["id"].lower(): r["properties"] for r in rendered["predictedResources"]
                        if "/microsoft.documentdb/" in r["id"].lower() or "/microsoft.apimanagement/" in r["id"].lower()}
                if not enabled:
                    assert rows == {}
                    continue
                assert len(rows) == 7, rows.keys()
                def props(suffix):
                    return next(v for k, v in rows.items() if k.endswith(suffix))
                assert props("/sqldatabases/commerce/containers/products")["resource"]["partitionKey"]["paths"] == ["/sku"]
                grant = next(v for k, v in rows.items() if "/sqlroleassignments/" in k)
                assert grant["scope"].endswith("/dbs/commerce/colls/products") and grant["principalId"] == profile["catalogPrincipalId"]
                assert grant["roleDefinitionId"].endswith("/00000000-0000-0000-0000-000000000001")
                for service, paths in (("catalog", {"/items/{sku}"}), ("orders", {"/", "/{order_id}"})):
                    suffix = "/apis/commerce-" + service
                    api = props(suffix)
                    assert api["path"] == "shop/" + service and api["serviceUrl"] == "https://" + profile[service + "Host"]
                    assert api["subscriptionRequired"] and api["protocols"] == ["https"]
                    assert set(json.loads(api["value"])["paths"]) == paths
                    root = ElementTree.fromstring(props(suffix + "/policies/policy")["value"])
                    assert root.find("inbound/authentication-managed-identity").get("resource") == "api://" + profile[service + "AppId"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    verify(parser.parse_args().bicep)
    print("Validated both gateway routes and the document-reader scope in four snapshots.")
