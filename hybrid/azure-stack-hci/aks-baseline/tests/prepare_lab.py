"""Provision a disposable kind cluster with upstream Calico, MetalLB and Flux agents."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
from urllib.request import urlopen
import yaml

NODE="kindest/node@sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5"
CALICO=("calico-v3.33.1.yaml","https://raw.githubusercontent.com/projectcalico/calico/v3.33.1/manifests/calico.yaml","3368e62807b949438842e31f46c9b6df741731b4c755d0a622dd062b2cb20495")
METAL=("metallb-v0.16.2.yaml","https://raw.githubusercontent.com/metallb/metallb/v0.16.2/config/manifests/metallb-native.yaml","e5f7c268f114c446dc60aaad71b7cabf861f637743e033e354d7d48592807c6d")
IMAGES={
 "quay.io/calico/calico:v3.33.1":"fc7c26a079896ada2bea3b0bd7732430e0b095a9af726ed2150fe0894d748d4b",
 "quay.io/calico/node:v3.33.1":"1820b229f4aa6192bd2fc73930fcebd724387e6b8ff944c45061e81529bbd337",
 "quay.io/calico/third-party-cni-plugins:v3.33.1":"3e1f07559df83c36cc3ff6db7d288e8893893ea9517434d5d9cf1e326737b6f3",
 "quay.io/metallb/controller:v0.16.2":"34a6f107f29c4fc6e9d084a7f3bdb781aae7b5ee2b534195a2775ab68c09c503",
 "quay.io/metallb/speaker:v0.16.2":"01666518b091a6651d68891c802db84b2219495d7e0e41c2e61c46f9976be231",
 "ghcr.io/fluxcd/source-controller:v1.10.2":"1405a9e460833df9aff920664243c0df271f42be05e0bf38db31d2b7e9ebbaab",
 "ghcr.io/fluxcd/kustomize-controller:v1.10.2":"e122808057ef0f6a3cb7fbd8e256b5a528d8a59f41d237f2d6664f54481c26d9",
 "mirror.gcr.io/library/python:3.13-alpine":"b47659d21a60135f52f162f9a9234784dcef99bdbaf6cd57c8486bfd0eddb29d",
}
def run(*args,data=None,check=True):
    out=subprocess.run([str(a) for a in args],input=data,text=True,encoding="utf-8",errors="replace",capture_output=True)
    if check and out.returncode: raise RuntimeError(str(args[:5])+": "+out.stderr[-1400:]+out.stdout[-400:])
    return out.stdout.strip()

def read(cache,spec):
    filename,url,digest=spec
    path=cache/filename
    if not path.exists():
        with urlopen(url,timeout=45) as response:
            path.write_bytes(response.read())
    raw=path.read_bytes()
    assert hashlib.sha256(raw).hexdigest()==digest,filename
    return list(yaml.safe_load_all(raw))

def setup(args):
    if args.cluster in run(args.kind,"get","clusters").splitlines(): raise ValueError("Choose an unused local cluster name")
    args.cache.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        work=Path(tmp)
        config={"kind":"Cluster","apiVersion":"kind.x-k8s.io/v1alpha4","networking":{"disableDefaultCNI":True,"podSubnet":"10.244.0.0/16"},
                "nodes":[{"role":r} for r in ["control-plane","worker","worker"]]}
        (work/"kind.yaml").write_text(yaml.safe_dump(config))
        run(args.kind,"create","cluster","--name",args.cluster,"--image",NODE,"--config",work/"kind.yaml","--kubeconfig",args.kubeconfig)
        print("Created local control plane and two workers.",flush=True)
        for tag,digest in IMAGES.items():
            known=run("docker","image","inspect",tag,"--format","{{json .RepoDigests}}",check=False)
            if not known or not any(v.endswith(digest) for v in json.loads(known)):
                repo=tag.rsplit(":",1)[0]+"@sha256:"+digest
                run("docker","pull",repo)
                run("docker","tag",repo,tag)
        run(args.kind,"load","docker-image",*IMAGES,"--name",args.cluster)
        # An imported multi-platform manifest can lose the upstream digest reference in containerd.
        app="mirror.gcr.io/library/python:3.13-alpine"
        target=app.rsplit(":",1)[0]+"@sha256:"+IMAGES[app]
        for node in run(args.kind,"get","nodes","--name",args.cluster).splitlines():
            run("docker","exec",node,"ctr","-n","k8s.io","images","tag","--force",app,target)
        kube=["kubectl","--kubeconfig",args.kubeconfig]
        calico=read(args.cache,CALICO)
        for obj in calico:
            if obj["kind"]=="ConfigMap" and obj["metadata"]["name"]=="calico-config":
                obj["data"]["calico_backend"]="vxlan"
            if obj["kind"]=="DaemonSet" and obj["metadata"]["name"]=="calico-node":
                c=obj["spec"]["template"]["spec"]["containers"][0]
                values={"CALICO_IPV4POOL_IPIP":"Never","CALICO_IPV4POOL_VXLAN":"Always","CLUSTER_TYPE":"k8s"}
                for entry in c["env"]:
                    if entry["name"] in values:entry["value"]=values[entry["name"]]
                c["env"].append({"name":"CALICO_IPV4POOL_CIDR","value":"10.244.0.0/16"})
                for probe in ["livenessProbe","readinessProbe"]:
                    c[probe]["exec"]["command"]=[v for v in c[probe]["exec"]["command"] if "bird" not in v]
        run(*kube,"apply","--server-side","-f","-",data=yaml.safe_dump_all(calico))
        run(*kube,"-n","kube-system","rollout","status","ds/calico-node","--timeout=210s")
        run(*kube,"wait","--for=condition=Ready","nodes","--all","--timeout=150s")
        print("Calico and all local nodes ready.",flush=True)
        run(*kube,"apply","--server-side","-f","-",data=yaml.safe_dump_all(read(args.cache,METAL)))
        run(*kube,"-n","metallb-system","rollout","status","deployment/controller","--timeout=150s")
        run(*kube,"-n","metallb-system","rollout","status","daemonset/speaker","--timeout=150s")
        rendered=run(args.flux,"install","--components","source-controller,kustomize-controller","--export")
        if not all(tag in rendered for tag in IMAGES if "fluxcd" in tag): raise ValueError("Use Flux CLI v2.10.1")
        run(*kube,"apply","--server-side","-f","-",data=rendered)
        for controller in ["source-controller","kustomize-controller"]:
            run(*kube,"-n","flux-system","rollout","status","deployment/"+controller,"--timeout=150s")
        print("MetalLB and Flux controllers ready.",flush=True)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kind",default="kind")
    parser.add_argument("--flux",default="flux")
    parser.add_argument("--cluster",required=True)
    parser.add_argument("--kubeconfig",required=True,type=Path)
    parser.add_argument("--cache",required=True,type=Path)
    setup(parser.parse_args())
