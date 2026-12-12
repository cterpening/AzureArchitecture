"""Exercise one Radius application against two recipes on a caller-supplied disposable kind cluster."""
import argparse
import base64
from contextlib import ExitStack
import io
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import time
from urllib.error import URLError
from uuid import uuid4
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from relay import request,sync


def check(args):
    env = dict(os.environ,KUBECONFIG=args.kubeconfig,BICEP=args.bicep)
    def run(*cmd,**options):
        return subprocess.run(cmd,env=env,text=True,check=True,**options)
    def kube(*cmd,**options):
        return run("kubectl","--context","kind-"+args.cluster,*cmd,**options)
    def apply(obj):
        kube("apply","-f","-",input=json.dumps(obj))
    def rad(*cmd):
        run(args.rad,*cmd,"--config",args.config)
    def namespace(name):
        apply({"apiVersion":"v1","kind":"Namespace","metadata":{"name":name}})
    def archive(profile):
        data = io.BytesIO()
        with ZipFile(data,"w") as pack:
            pack.write(ROOT / "recipes" / profile / "main.tf","main.tf")
        return base64.b64encode(data.getvalue()).decode()
    def service(ns,name,port,container_port):
        apply({"apiVersion":"v1","kind":"Service","metadata":{"name":name,"namespace":ns},
               "spec":{"selector":{"app":name},"ports":[{"port":port,"targetPort":container_port}]}})
    def platform_journal(ns,name,image):
        service(ns,name,6379,6379)
        apply({"apiVersion":"apps/v1","kind":"StatefulSet","metadata":{"name":name,"namespace":ns},
               "spec":{"serviceName":name,"replicas":1,"selector":{"matchLabels":{"app":name}},
                       "template":{"metadata":{"labels":{"app":name}},"spec":{"containers":[{
                           "name":"journal","image":image,"args":["--appendonly","yes","--appendfsync","always"],
                           "readinessProbe":{"tcpSocket":{"port":6379},"periodSeconds":2},
                           "volumeMounts":[{"name":"data","mountPath":"/data"}]}]}},
                       "volumeClaimTemplates":[{"metadata":{"name":"data"},"spec":{"accessModes":["ReadWriteOnce"],
                           "resources":{"requests":{"storage":"128Mi"}}}}]}})
        kube("rollout","status","-n",ns,"statefulset/"+name,"--timeout=240s")
    def forwarded(stack,ns):
        s = socket.socket()
        s.bind(("127.0.0.1",0))
        port = s.getsockname()[1]
        s.close()
        proc = subprocess.Popen(["kubectl","--context","kind-"+args.cluster,"-n",ns,"port-forward",
                                 "service/dispatch",f"{port}:8080"],env=env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        def stop():
            proc.terminate()
            proc.wait(timeout=10)
        stack.callback(stop)
        url = f"http://127.0.0.1:{port}"
        for _ in range(100):
            if proc.poll() is not None:
                raise RuntimeError("Port forwarding exited")
            try:
                if request(url,"/health")[0] == 200:
                    return url
            except (URLError,ConnectionError):
                pass
            time.sleep(0.5)
        raise TimeoutError(ns+" dispatch endpoint")

    def change(order,status,previous=""):
        return {"event":str(uuid4()),"order":order,"status":status,"previous":previous}

    with tempfile.TemporaryDirectory() as directory, ExitStack() as stack:
        temp = Path(directory)
        ns_source = "adaptive-platform"
        for ns in (ns_source,"adaptive-cloud","adaptive-edge","adaptive-cloud-runtime","adaptive-edge-runtime"):
            namespace(ns)
        for site in ("connected","edge"):
            zip_name = site+".zip"
            apply({"apiVersion":"v1","kind":"ConfigMap","metadata":{"namespace":ns_source,"name":"recipe-"+site},
                   "binaryData":{zip_name:archive(site)}})
        name = "recipe-server"
        service(ns_source,name,80,8080)
        apply({"apiVersion":"apps/v1","kind":"Deployment","metadata":{"name":name,"namespace":ns_source},
               "spec":{"selector":{"matchLabels":{"app":name}},"template":{"metadata":{"labels":{"app":name}},
               "spec":{"containers":[{"name":"http","image":"nginxinc/nginx-unprivileged:1.29-alpine",
                   "volumeMounts":[{"name":"recipes","mountPath":"/usr/share/nginx/html","readOnly":True}]}],
                   "volumes":[{"name":"recipes","projected":{"sources":[{"configMap":{"name":"recipe-"+s}}
                              for s in ("connected","edge")]}}]}}}})
        kube("rollout","status","-n",ns_source,"deploy/"+name,"--timeout=180s")
        platform_journal("adaptive-cloud","shared-journal","redis:8-alpine")
        platform_journal("adaptive-edge","site-journal","valkey/valkey:8.1-alpine")
        image = "adaptive-dispatch:"+args.cluster
        run("docker","build","-t",image,str(ROOT))
        run(args.kind,"load","docker-image","--name",args.cluster,image)
        for file in ("app","environment"):
            run(args.bicep,"build",str(ROOT/(file+".bicep")),"--outfile",str(temp/(file+".json")))
        for ns,profile,settings in (("adaptive-cloud","connected",{"host":"shared-journal.adaptive-cloud.svc.cluster.local"}),
                                    ("adaptive-edge","edge",{})):
            rad("group","create",ns)
            def deploy(file,values):
                params=temp/(ns+file+".parameters.json")
                params.write_text(json.dumps({"$schema":"https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
                    "contentVersion":"1.0.0.0","parameters":{k:{"value":v} for k,v in values.items()}}))
                target = ["--environment",values["environmentId"]] if file == "app" else []
                rad("deploy",str(temp/(file+".json")),"--group",ns,*target,"--parameters","@"+str(params))
            deploy("environment",{"name":ns,"namespace":ns+"-runtime","recipeUrl":"http://recipe-server.adaptive-platform.svc.cluster.local/"+profile+".zip","settingsJson":json.dumps(settings)})
            deploy("app",{"namespace":ns,"environmentId":"/planes/radius/local/resourceGroups/"+ns+"/providers/Applications.Core/environments/"+ns,
                          "image":image,"journalTls":False})
            kube("rollout","status","-n",ns,"deploy/dispatch","--timeout=180s")
        cloud = forwarded(stack,"adaptive-cloud")
        edge = forwarded(stack,"adaptive-edge")
        first = change("WO-21","scheduled")
        assert request(cloud,"/events",first)[1]["result"] == "applied"
        assert request(edge,"/imports",first)[1]["result"] == "applied"
        kube("scale","-n","adaptive-cloud","statefulset/shared-journal","--replicas=0")
        kube("wait","-n","adaptive-cloud","--for=delete","pod/shared-journal-0","--timeout=120s")
        assert request(cloud,"/health")[0] == 503
        arrived = change("WO-21","arrived",first["event"])
        done = change("WO-21","complete",arrived["event"])
        conflict = change("WO-88","scheduled")
        for row in (arrived,done,conflict):
            assert request(edge,"/events",row)[1]["result"] == "applied"
        kube("delete","pod","-n","adaptive-edge","site-journal-0")
        kube("rollout","status","-n","adaptive-edge","statefulset/site-journal","--timeout=120s")
        kube("rollout","restart","-n","adaptive-edge","deploy/dispatch")
        kube("rollout","status","-n","adaptive-edge","deploy/dispatch","--timeout=120s")
        edge = forwarded(stack,"adaptive-edge")
        assert len(request(edge,"/outbox")[1]) == 3
        kube("scale","-n","adaptive-cloud","statefulset/shared-journal","--replicas=1")
        kube("rollout","status","-n","adaptive-cloud","statefulset/shared-journal","--timeout=120s")
        cloud = forwarded(stack,"adaptive-cloud")
        assert request(cloud,"/events",change("WO-88","arrived"))[1]["result"] == "applied"
        # Drop the acknowledgement after the first import. The relay must accept the exact duplicate.
        assert request(cloud,"/imports",arrived)[1]["result"] == "applied"
        assert request(cloud,"/imports",arrived)[1]["result"] == "duplicate"
        outcome = sync(edge,cloud)
        assert outcome["forwarded"] == [arrived["event"],done["event"]]
        assert outcome["conflicts"] == {conflict["event"]:"revision_conflict"}
        assert request(edge,"/outbox")[1] == [conflict]
        assert request(cloud,"/orders/WO-21")[1] == request(edge,"/orders/WO-21")[1] == {"event":done["event"],"status":"complete"}
        print(json.dumps({"image":image,"disconnectedWrites":3,"forwarded":2,"retainedConflicts":1,"finalStatus":"complete"}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("rad","kind","bicep","kubeconfig","config","cluster"):
        parser.add_argument("--"+key,required=True)
    check(parser.parse_args())
