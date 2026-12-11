"""Render a bounded Kubernetes Job bound to the deployment's federated workload identity."""
import argparse
import json
from pathlib import Path
import re
from uuid import UUID


def job_spec(name,image,env,parallel,completions):
    if not re.fullmatch(r"[a-z][a-z0-9-]{0,47}",name) or not 1 <= parallel <= completions <= 1000:
        raise ValueError("Supply a DNS-safe job name and 1–1000 completions, at least as many as parallel workers.")
    security={"runAsNonRoot":True,"runAsUser":65532,"allowPrivilegeEscalation":False,
              "readOnlyRootFilesystem":True,"capabilities":{"drop":["ALL"]}}
    container={"name":"worker","image":image,"env":[{"name":k,"value":v} for k,v in env.items()],
               "securityContext":security,"resources":{"requests":{"cpu":"100m","memory":"128Mi"},
               "limits":{"cpu":"1","memory":"384Mi"}},"volumeMounts":[{"name":"temp","mountPath":"/tmp"}]}
    pod={"serviceAccountName":"transfer-worker","restartPolicy":"Never","securityContext":{"seccompProfile":{"type":"RuntimeDefault"}},
         "containers":[container],"volumes":[{"name":"temp","emptyDir":{}}]}
    return {"apiVersion":"batch/v1","kind":"Job","metadata":{"name":name,"namespace":"batch"},
            "spec":{"backoffLimit":8,"parallelism":parallel,"completions":completions,"activeDeadlineSeconds":1800,
                    "template":{"metadata":{"labels":{"azure.workload.identity/use":"true"}},"spec":pod}}}


def manifest(contract,image,name,limit,parallel,completions):
    if not re.fullmatch(r"[a-z0-9][a-z0-9.-]+/[a-z0-9._/-]+@sha256:[0-9a-f]{64}",image):
        raise ValueError("Supply a published container image pinned by digest.")
    if (not re.fullmatch(r"[a-z0-9-]+\.servicebus\.windows\.net",contract["brokerHost"]) or contract["queue"]!="transfers"
        or not re.fullmatch(r"[a-z0-9.-]+\.database\.windows\.net",contract["sqlHost"])
        or not re.fullmatch("[A-Za-z][A-Za-z0-9_]{0,63}",contract["database"]) or not 1 <= limit <= 1000):
        raise ValueError("Invalid batch contract or per-pod limit.")
    ns={"apiVersion":"v1","kind":"Namespace","metadata":{"name":"batch"}}
    sa={"apiVersion":"v1","kind":"ServiceAccount","metadata":{"name":"transfer-worker","namespace":"batch",
        "annotations":{"azure.workload.identity/client-id":str(UUID(contract["clientId"]))}}}
    env={"SERVICE_BUS_HOST":contract["brokerHost"],"QUEUE":contract["queue"],"MAX_MESSAGES":str(limit),
         "JDBC_URL":f'jdbc:sqlserver://{contract["sqlHost"]}:1433;databaseName={contract["database"]};encrypt=true;trustServerCertificate=false'}
    return {"apiVersion":"v1","kind":"List","items":[ns,sa,job_spec(name,image,env,parallel,completions)]}


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("contract",type=Path)
    cli.add_argument("--image",required=True)
    cli.add_argument("--name",required=True)
    cli.add_argument("--max-messages",type=int,default=32)
    cli.add_argument("--parallelism",type=int,default=2)
    cli.add_argument("--completions",type=int,default=4)
    args=cli.parse_args()
    print(json.dumps(manifest(json.loads(args.contract.read_text(encoding="utf-8-sig")),args.image,args.name,
                              args.max_messages,args.parallelism,args.completions),indent=2))
