"""Test the shipped GitOps workload from outside the local network and from inside the cluster."""
import argparse
import base64
import ipaddress
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import uuid
from prepare_lab import run

ROOT=Path(__file__).resolve().parents[1]
GIT_IMAGE="alpine/git@sha256:4a0e72d49596a1f5d3701aeedafdadc5c0da4062be4657c7bdc4017387f591cc"
CLIENT="mirror.gcr.io/library/python@sha256:b47659d21a60135f52f162f9a9234784dcef99bdbaf6cd57c8486bfd0eddb29d"
NS="local-baseline"

def until(action,label,seconds=180):
    deadline=time.monotonic()+seconds
    error=None
    while time.monotonic()<deadline:
        try:
            if action(): return
        except (RuntimeError,ValueError,KeyError) as exc:
            error=exc
        time.sleep(1)
    raise AssertionError(label) from error

def exercise(args,work):
    kube=["kubectl","--kubeconfig",args.kubeconfig]
    if run(*kube,"config","current-context")!="kind-"+args.cluster: raise ValueError("Use the matching disposable kind kubeconfig.")
    if run(*kube,"get","namespace",NS,"--ignore-not-found","-o","name"): raise ValueError("Choose a clean fixture cluster.")
    def apply(obj):
        run(*kube,"apply","-f","-",data=json.dumps(obj))
    def get(kind,name,ns=NS):
        return json.loads(run(*kube,"-n",ns,"get",kind,name,"-o","json"))
    gitname="local-aks-git-"+uuid.uuid4().hex[:8]
    client="local-aks-client-"+uuid.uuid4().hex[:8]
    keys=work/"keys"
    keys.mkdir()
    src=work/"source"
    src.mkdir()
    shutil.copytree(ROOT/"workload",src/"workload")
    git=["git","-C",src,"-c","user.name=Fixture","-c","user.email=fixture@example.test","-c","core.autocrlf=false"]
    run(*git,"init","-b","main","-q")
    run(*git,"add","workload")
    run(*git,"commit","-q","-m","Local baseline")
    commit=run(*git,"rev-parse","HEAD")
    bare=work/"repo.git"
    run("git","clone","--bare","--quiet",src,bare)
    for target in [work/"client",keys/"host"]:
        run(args.ssh_keygen,"-q","-t","ed25519","-N","","-f",target)
    shutil.copy(work/"client.pub",keys/"client.pub")
    (keys/"serve.sh").write_bytes((ROOT.parents[2]/"compute/aks-baseline/examples/gitops/tests/serve_git.sh").read_bytes().replace(b"\r\n",b"\n"))
    git_created=client_created=False
    try:
        run("docker","run","-d","--name",gitname,"--network","kind","--entrypoint","/bin/sh","-v",str(keys)+":/fixture-server:ro","-v",str(bare)+":/repo.git:ro",GIT_IMAGE,"/fixture-server/serve.sh")
        git_created=True
        run("docker","run","-d","--name",client,"--network","kind",CLIENT,"sleep","infinity")
        client_created=True
        network=json.loads(run("docker","network","inspect","kind"))[0]
        net=next(ipaddress.ip_network(n["Subnet"]) for n in network["IPAM"]["Config"] if ":" not in n["Subnet"])
        taken={data["IPv4Address"].split("/")[0] for data in network["Containers"].values()}
        available=[str(net[-n]) for n in range(16,100) if str(net[-n]) not in taken]
        addr=available[0]
        pool={"apiVersion":"metallb.io/v1beta1","kind":"IPAddressPool","metadata":{"name":"applications","namespace":"metallb-system"},
              "spec":{"addresses":[addr+"/32"],"serviceAllocation":{"serviceSelectors":[{"matchLabels":{"app.kubernetes.io/part-of":"azure-local-baseline"}}]}}}
        until(lambda: (apply(pool) or True),"MetalLB admission webhook")
        apply({"apiVersion":"metallb.io/v1beta1","kind":"L2Advertisement","metadata":{"name":"applications","namespace":"metallb-system"},"spec":{"ipAddressPools":["applications"]}})
        host=network["Containers"][run("docker","inspect",gitname,"--format","{{.Id}}")]["IPv4Address"].split("/")[0]
        key=(keys/"host.pub").read_text().split()
        meta={"name":"baseline","namespace":"flux-system"}
        secret={"identity":(work/"client").read_bytes(),"identity.pub":(work/"client.pub").read_bytes(),"known_hosts":f"[{host}]:2222 {key[0]} {key[1]}\n".encode()}
        apply({"apiVersion":"v1","kind":"Secret","metadata":meta,"data":{k:base64.b64encode(v).decode() for k,v in secret.items()}})
        apply({"apiVersion":"source.toolkit.fluxcd.io/v1","kind":"GitRepository","metadata":meta,
               "spec":{"interval":"10s","url":f"ssh://root@{host}:2222/repo.git","ref":{"commit":commit},"secretRef":{"name":"baseline"}}})
        apply({"apiVersion":"kustomize.toolkit.fluxcd.io/v1","kind":"Kustomization","metadata":meta,
               "spec":{"interval":"10s","retryInterval":"5s","timeout":"90s","path":"./workload","prune":True,"wait":True,"sourceRef":{"kind":"GitRepository","name":"baseline"}}})
        until(lambda:get("kustomization","baseline","flux-system").get("status",{}).get("lastAppliedRevision","").endswith(commit),"Flux applied the exact workload commit",240)
        assert get("gitrepository","baseline","flux-system")["status"]["artifact"]["revision"].endswith(commit)
        assert get("service","web")["status"]["loadBalancer"]["ingress"][0]["ip"]==addr
        def external():
            return json.loads(run("docker","exec",client,"python","-c","import sys,urllib.request; print(urllib.request.urlopen('http://'+sys.argv[1],timeout=5).read().decode())",addr))
        initial=external()
        identifier=initial["id"]
        uuid.UUID(identifier)
        store=get("service","store")["spec"]["clusterIP"]
        # An untrusted pod has unrestricted egress in another namespace; only the store ingress policy can block this connection.
        runner={"apiVersion":"v1","kind":"Pod","metadata":{"name":"visitor","namespace":"default"},"spec":{"restartPolicy":"Never","containers":[{"name":"visitor","image":CLIENT,"command":["sleep","infinity"]}]}}
        apply(runner)
        run(*kube,"-n","default","wait","--for=condition=Ready","pod/visitor","--timeout=90s")
        positive="import sys,urllib.request; print(urllib.request.urlopen('http://'+sys.argv[1],timeout=5).read().decode())"
        assert json.loads(run(*kube,"-n","default","exec","visitor","--","python","-c",positive,get("service","web")["spec"]["clusterIP"]))["id"]==identifier
        negative="import errno,socket,sys; s=socket.socket(); s.settimeout(2); assert s.connect_ex((sys.argv[1],8080)) in [errno.EAGAIN,errno.ETIMEDOUT]"
        run(*kube,"-n","default","exec","visitor","--","python","-c",negative,store)
        rejected=runner|{"metadata":{"name":"privileged","namespace":NS},"spec":{"containers":[{"name":"x","image":CLIENT,"securityContext":{"privileged":True}}]}}
        attempt=subprocess.run([*kube,"apply","--dry-run=server","-f","-"],input=json.dumps(rejected),text=True,capture_output=True)
        assert attempt.returncode and "restricted" in attempt.stderr and "privileged" in attempt.stderr
        # Flux restores replicas changed by a manual patch.
        run(*kube,"-n",NS,"scale","deployment/web","--replicas=1")
        until(lambda:get("deployment","web")["spec"]["replicas"]==2 and get("deployment","web")["status"].get("readyReplicas")==2,"replica drift repaired")
        rows=json.loads(run(*kube,"-n",NS,"get","pod","-l","app=web","-o","json"))["items"]
        assert len({p["spec"]["nodeName"] for p in rows})==2
        name=rows[0]["metadata"]["name"]
        old=rows[0]["metadata"]["uid"]
        run(*kube,"create","--raw",f"/api/v1/namespaces/{NS}/pods/{name}/eviction","-f","-",data=json.dumps({"apiVersion":"policy/v1","kind":"Eviction","metadata":{"name":name,"namespace":NS}}))
        assert external()["id"]==identifier
        until(lambda:old not in [p["metadata"]["uid"] for p in json.loads(run(*kube,"-n",NS,"get","pod","-l","app=web","-o","json"))["items"]] and get("deployment","web")["status"].get("readyReplicas")==2,"available replicas after eviction")
        pvc=get("pvc","state")["spec"]["volumeName"]
        run(*kube,"-n",NS,"delete","pod","-l","app=store","--wait=true")
        until(lambda:external()["id"]==identifier,"persistent store recovered",120)
        assert get("pvc","state")["spec"]["volumeName"]==pvc
        print("Verified Flux commit pin and drift correction, L2 access from outside Kubernetes, Calico denied private access, restricted admission, replica eviction and PVC data recovery.",flush=True)
    except Exception:
        for diagnostic in [["get","pods","-A","-o","wide"],["-n","flux-system","get","kustomization,gitrepository"],["-n",NS,"get","events","--sort-by=.lastTimestamp"]]:
            print(run(*kube,*diagnostic,check=False)[-4000:],flush=True)
        raise
    finally:
        if client_created:run("docker","rm","-f",client,check=False)
        if git_created:run("docker","rm","-f",gitname,check=False)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cluster",required=True)
    parser.add_argument("--kubeconfig",required=True,type=Path)
    parser.add_argument("--ssh-keygen",default="ssh-keygen")
    with tempfile.TemporaryDirectory() as tmp:
        exercise(parser.parse_args(),Path(tmp))
