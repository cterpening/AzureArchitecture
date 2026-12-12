"""Verify both Bicep variants and the rendered Kubernetes identity and queue/database boundary."""
import argparse
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT.parents[1]/"scripts"/"avm-bicep-batches"))
sys.path.insert(0,str(ROOT/"transaction-batch"))
from check import build,snapshot
from render import manifest


def check(cli):
    cfg={"namespaceName":"transferworkerfixture","sqlHost":"retail.00001111.database.windows.net","database":"retail"}
    with TemporaryDirectory() as tmp:
        for variant in ("bicep","AVM_Bicep"):
            arm=Path(tmp)/(variant+".json")
            build(cli,ROOT/variant/"main.bicep",arm)
            for enabled in (False,True):
                plan=snapshot(cli,arm,{"transactionBatch":cfg} if enabled else {},variant+str(enabled),
                              tenant_id="00000000-0000-0000-0000-000000000001")
                resources=plan["predictedResources"]
                queues=[r for r in resources if r["type"].lower()=="microsoft.servicebus/namespaces/queues"]
                output=plan["outputs"]["transactionBatchContract"]
                if not enabled:
                    assert not queues and not output
                    continue
                queue,=queues
                assert queue["properties"]["lockDuration"]=="PT1M" and queue["properties"]["maxDeliveryCount"]==8
                brokers=[r for r in resources if r["type"].lower()=="microsoft.servicebus/namespaces"]
                assert len(brokers)==1 and brokers[0]["sku"]["name"]=="Premium" and brokers[0]["properties"]["disableLocalAuth"]
                grants=[r for r in resources if r["type"].lower().endswith("roleassignments") and "/queues/transfers/" in r["id"]]
                assert len(grants)==1 and grants[0]["properties"]["roleDefinitionId"].endswith("4f6d3b9b-027b-4f4c-9142-0e5a2a2247e0")
                assert any(r.get("properties",{}).get("subject")=="system:serviceaccount:batch:transfer-worker" for r in resources)
                assert cfg["sqlHost"] in str(output) and cfg["namespaceName"] in str(output)
    result=manifest({"brokerHost":"transferworkerfixture.servicebus.windows.net","queue":"transfers","sqlHost":cfg["sqlHost"],
                     "database":"retail","clientId":"00000000-0000-0000-0000-000000000001"},"repo.test/jobs@sha256:"+"1"*64,"retail-042",8,3,10)
    ns,sa,job=result["items"]
    spec=job["spec"]["template"]["spec"]
    assert sa["metadata"]["name"]==spec["serviceAccountName"] and ns["metadata"]["name"]==job["metadata"]["namespace"]
    assert job["spec"]["parallelism"]==3 and job["spec"]["completions"]==10
    assert spec["containers"][0]["securityContext"]["runAsNonRoot"]


if __name__=="__main__":
    cli=argparse.ArgumentParser()
    cli.add_argument("--bicep",default="bicep")
    check(cli.parse_args().bicep)
    print("Four Bicep profiles and the federated Kubernetes Job passed.")
