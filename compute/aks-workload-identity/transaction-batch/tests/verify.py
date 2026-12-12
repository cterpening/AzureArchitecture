"""Run the same JMS/JDBC worker on real Kubernetes, terminating a pod after its SQL commit."""
import argparse
import json
import os
from pathlib import Path
import secrets
import subprocess
import sys
import tempfile
import time
from uuid import uuid4

HERE=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(HERE))
from render import job_spec


def run(*args, **kw):
    return subprocess.run(args,check=True,text=True,**kw)


def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--kind",default="kind")
    cli.add_argument("--node-image",default="kindest/node:v1.37.0")
    args=cli.parse_args()
    name="transfer-"+uuid4().hex[:8]
    image=name+":fixture"
    password=secrets.token_urlsafe(22)
    with tempfile.TemporaryDirectory() as tmp:
        kube=str(Path(tmp)/"config")
        def k(*cmd,**kw):
            return run("kubectl","--kubeconfig",kube,"--context","kind-"+name,*cmd,**kw)
        def apply(obj):
            k("apply","-f","-",input=json.dumps(obj))
        broker=name+"-amqp"
        store=name+"-sql"
        services=[]
        try:
            run("docker","build","--target","fixture","-t",image,str(HERE))
            run(args.kind,"create","cluster","--name",name,"--kubeconfig",kube,"--image",args.node_image,"--wait","150s")
            run(args.kind,"load","docker-image","--name",name,image)
            def service(label,*options):
                run("docker","run","--detach","--network","kind","--name",label,*options,stdout=subprocess.DEVNULL)
                services.append(label)
                data=json.loads(subprocess.check_output(["docker","inspect",label]))[0]
                return data["NetworkSettings"]["Networks"]["kind"]["IPAddress"]
            host=service(broker,"-e","ARTEMIS_USER=ledger","-e","ARTEMIS_PASSWORD="+password,
                         "apache/artemis@sha256:fb886e019eea08d40e90dab904259a4d226745f6c407af2d7c406e92d809e1c1")
            db=service(store,"jonathanpotts/babelfishpg@sha256:a2c5e6381b2984c251d25ac22171d095e95e5156e45770dd6c0da10384c7712b",
                       "-u","ledger","-p",password)
            for _ in range(60):
                ready=subprocess.run(["docker","exec",store,"bash","-c",
                                      'test "$(cat /proc/1/comm)" = postgres && echo > /dev/tcp/127.0.0.1/1433'],capture_output=True)
                if ready.returncode==0: break
                time.sleep(1)
            apply({"apiVersion":"v1","kind":"Namespace","metadata":{"name":"batch"}})
            apply({"apiVersion":"v1","kind":"ServiceAccount","metadata":{"namespace":"batch","name":"transfer-worker"}})
            env={"FIXTURE_AMQP":f"amqp://{host}:5672?jms.prefetchPolicy.queuePrefetch=1","FIXTURE_USER":"ledger",
                 "JDBC_URL":f"jdbc:sqlserver://{db}:1433;databaseName=master;encrypt=false","QUEUE":"transfers"}
            apply({"apiVersion":"v1","kind":"Secret","metadata":{"name":"fixture","namespace":"batch"},
                   "stringData":{"FIXTURE_PASSWORD":password}})
            def job(label,argv,count=1,parallel=1,kind="Job"):
                body=job_spec(label,image,env,parallel,count)
                pod=body["spec"]["template"]["spec"]
                c=pod["containers"][0]
                c.update({"args":argv,"imagePullPolicy":"Never","envFrom":[{"secretRef":{"name":"fixture"}}]})
                if kind=="Pod":
                    apply({"apiVersion":"v1","kind":kind,"metadata":{"name":label,"namespace":"batch"},"spec":pod})
                else:
                    apply(body)
                    try:
                        k("wait","-n","batch","--for=condition=complete","job/"+label,"--timeout=240s")
                    finally:
                        logs=k("logs","-n","batch","-l","job-name="+label,"--tail=-1","--max-log-requests=20",capture_output=True)
                        print(logs.stdout,flush=True)
                    return logs.stdout
            job("seed",["init"])
            job("interrupt",["interrupt"],kind="Pod")
            for _ in range(90):
                result=subprocess.run(["kubectl","--kubeconfig",kube,"-n","batch","logs","interrupt"],text=True,capture_output=True)
                if "SQL COMMITTED BEFORE ACK" in result.stdout: break
                time.sleep(1)
            else:
                raise TimeoutError("Interrupted pod never reached the database commit.")
            k("-n","batch","delete","pod","interrupt","--force","--grace-period=0")
            logs=job("resume",["run","8"],count=10,parallel=3)
            if "tx=00000000-0000-4000-8000-000000000001 applied=false redelivered=true" not in logs:
                raise AssertionError("No proof of broker redelivery after the SQL commit.")
            job("reconcile",["verify"])
        finally:
            for svc in services:
                run("docker","rm","-f","-v",svc,stdout=subprocess.DEVNULL)
            run(args.kind,"delete","cluster","--name",name,"--kubeconfig",kube)


if __name__=="__main__":
    main()
