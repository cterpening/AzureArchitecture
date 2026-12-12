"""Compile and inspect enabled and disabled ADF resources in both Bicep roots."""
import argparse
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT.parents[1] / "scripts" / "avm-bicep-batches"))
from check import build, snapshot


def check(cli):
    identity = "00000000-0000-0000-0000-000000000001"
    config = {"server": "db2.corp.example:5046", "database": "APP", "username": "ADFSYNC",
              "certificateCommonName": "db2.corp.example", "passwordSecret": "db2-reader",
              "sqlAdminLogin": "pilot-admin", "sqlAdminObjectId": identity}
    with TemporaryDirectory() as tmp:
        for variant in ("bicep","AVM_Bicep"):
            arm = Path(tmp) / (variant + ".json")
            build(cli, ROOT / variant / "main.bicep", arm)
            for enabled in (False,True):
                params = {"projectName":"mf","sqlAdminPassword":"Fixture-Only123!","resourceSuffix":"pilot1"}
                if enabled:
                    params["mainframeSync"] = config
                resources = snapshot(cli,arm,params,variant + str(enabled),tenant_id=identity)["predictedResources"]
                found = {r["id"].split("/")[-1]:r["properties"] for r in resources if
                         r["type"].lower().startswith("microsoft.datafactory/factories/")}
                if not enabled:
                    assert "SyncMainframeCustomers" not in found
                    continue
                assert found["MainframeRuntime"]["type"] == "SelfHosted"
                for name in ("MainframeDb2", "MainframeSql"):
                    assert found[name]["connectVia"]["referenceName"] == "MainframeRuntime"
                secret = found["MainframeDb2"]["typeProperties"]["password"]
                assert secret["type"] == "AzureKeyVaultSecret" and secret["secretName"] == config["passwordSecret"]
                target = found["MainframeSql"]["typeProperties"]
                assert target["authenticationType"] == "SystemAssignedManagedIdentity" and not target["trustServerCertificate"]
                plan = found["SyncMainframeCustomers"]
                assert plan["concurrency"] == 1
                checkpoint, high, copy, apply = plan["activities"]
                assert [a["type"] for a in (checkpoint,high,copy,apply)] == ["Lookup","Lookup","Copy","SqlServerStoredProcedure"]
                assert copy["dependsOn"][0]["activity"] == high["name"] and apply["dependsOn"][0]["activity"] == copy["name"]
                assert apply["typeProperties"]["storedProcedureName"] == "dbo.MfApply"
                assert {f["sink"]["name"] for f in copy["typeProperties"]["translator"]["mappings"]} == {
                    "CHANGE_ID","OP","CUSTOMER_ID","CREDIT_CENTS","RUN_ID"}
                assert any(r["id"].lower().endswith("/administrators/activedirectory") for r in resources)
                roles = [r for r in resources if r["type"].lower() == "microsoft.authorization/roleassignments"]
                assert any("/secrets/db2-reader" in (r["id"] + str(r.get("scope",""))).lower() and
                           r["properties"]["roleDefinitionId"].endswith("4633458b-17de-408a-b874-0445c86b69e6")
                           for r in roles), roles


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    check(parser.parse_args().bicep)
    print("Four Db2 journal pipeline profiles passed.")
