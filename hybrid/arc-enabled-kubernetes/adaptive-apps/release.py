"""Compile a private Radius application and environment into a version-controlled Arc release."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory
from urllib.parse import urlparse

import yaml

ROOT = Path(__file__).resolve().parent


def render(args):
    if not re.fullmatch(r"[a-z0-9](?:[-a-z0-9]{0,38}[a-z0-9])?",args.site):
        raise ValueError("Use a DNS label up to 40 characters for the site")
    if not re.fullmatch(r"[^ @]+@sha256:[a-f0-9]{64}",args.image):
        raise ValueError("Use an immutable application image digest")
    if urlparse(args.recipe_url).scheme != "https" or not urlparse(args.recipe_url).netloc:
        raise ValueError("Use the approved HTTPS recipe archive")
    if args.host and not re.fullmatch(r"[a-z0-9.-]+",args.host):
        raise ValueError("Use a DNS hostname for the connected journal")
    environment = "/planes/radius/local/resourceGroups/" + args.site + "/providers/Applications.Core/environments/" + args.site
    settings = {"host":args.host,"port":args.port} if args.host else {}
    targets = {
        "platform":("environment",{"name":args.site,"namespace":args.site+"-runtime","recipeUrl":args.recipe_url,"settingsJson":json.dumps(settings)}),
        "application":("app",{"environmentId":environment,"namespace":args.site,"image":args.image}),
    }
    with TemporaryDirectory() as tmp:
        for layer,(module,values) in targets.items():
            dest = args.output / layer
            dest.mkdir(parents=True,exist_ok=True)
            params = Path(tmp) / (layer+".json")
            params.write_text(json.dumps({"$schema":"https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
                "contentVersion":"1.0.0.0","parameters":{k:{"value":v} for k,v in values.items()}}))
            path = Path(tmp) / (layer+".yaml")
            subprocess.run([args.rad,"bicep","generate-kubernetes-manifest",str(ROOT/(module+".bicep")),
                            "--group",args.site,"--name","dispatch-"+layer,"--parameters","@"+str(params),
                            "--destination-file",str(path),"--config",args.config],check=True,env=dict(os.environ,BICEP=args.bicep))
            manifest = yaml.safe_load(path.read_text(encoding="utf-8-sig"))
            if manifest["kind"] != "DeploymentTemplate":
                raise ValueError("Expected a Radius DeploymentTemplate")
            manifest["metadata"]["namespace"] = args.site+"-delivery"
            (dest/"deployment.yaml").write_text(yaml.safe_dump(manifest,sort_keys=False),encoding="utf-8")
            (dest/"kustomization.yaml").write_text(yaml.safe_dump({"apiVersion":"kustomize.config.k8s.io/v1beta1",
                "kind":"Kustomization","resources":["deployment.yaml"]}),encoding="utf-8")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for name in ("site","image","recipe-url","config"):
        cli.add_argument("--"+name,required=True)
    cli.add_argument("--host")
    cli.add_argument("--port",type=int,default=6379)
    cli.add_argument("--rad",default="rad")
    cli.add_argument("--bicep",required=True)
    cli.add_argument("--output",type=Path,required=True)
    render(cli.parse_args())
