"""Validate Azure ML assets and exercise readiness, candidate rejection, promotion and rollback on kind."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
from urllib.request import urlopen
from uuid import uuid4

from assets import build
from shift import EXPECTED, check, shift


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--image", required=True, help="Locally built scoring image loaded on the disposable cluster")
    cli.add_argument("--kubeconfig", required=True)
    cli.add_argument("--schemas", action="store_true", help="Validate generated files against Microsoft-published schemas")
    args = cli.parse_args()
    base = ["kubectl", "--kubeconfig", args.kubeconfig]
    context = subprocess.check_output(base + ["config", "current-context"], text=True).strip()
    if not context.startswith("kind-"):
        raise ValueError("Use an isolated kind cluster")
    ns = "score-" + uuid4().hex[:10]
    cmd = base + ["-n", ns]

    def kube(*arguments, body=None):
        p = subprocess.run([*cmd, *arguments], input=body, capture_output=True, text=True)
        if p.returncode:
            raise RuntimeError(p.stderr)
        return p.stdout.strip()

    def apply(obj):
        kube("apply", "-f", "-", body=json.dumps(obj))

    def service(name, slot):
        return {"apiVersion": "v1", "kind": "Service", "metadata": {"name": name},
                "spec": {"type": "ClusterIP", "selector": {"slot": slot}, "ports": [{"port": 80, "targetPort": 8080}]}}

    kube("create", "namespace", ns)
    try:
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp) / "release"
            local_image_id = subprocess.check_output(["docker", "image", "inspect", "--format", "{{.Id}}", args.image], text=True).strip()
            build(folder, "sharedregistry", "local.example/runtime@" + local_image_id, "score-stage", "cluster-stage", "cpu")
            if args.schemas:
                from jsonschema import validate
                schemas = {}
                for path in folder.glob("*.json"):
                    body = json.loads(path.read_text())
                    if uri := body.get("$schema"):
                        if uri not in schemas:
                            with urlopen(uri, timeout=30) as response:
                                schemas[uri] = json.load(response)
                        validate(body, schemas[uri])
            for slot, version in [("blue", "1"), ("green", "2"), ("broken", "2")]:
                config = json.loads((folder / ("blue.json" if version == "1" else "green.json")).read_text())
                raw = (folder / ("model-" + version) / "model.json").read_bytes()
                digest = config["environment_variables"]["MODEL_SHA256"]
                assert hashlib.sha256(raw).hexdigest() == digest
                content = "{}" if slot == "broken" else raw.decode()
                apply({"apiVersion": "v1", "kind": "ConfigMap", "metadata": {"name": slot}, "immutable": True,
                       "data": {"model.json": content}})
                labels = {"slot": slot}
                pod = {"metadata": {"labels": labels}, "spec": {"securityContext": {"runAsUser": 10001, "runAsNonRoot": True},
                       "volumes": [{"name": "model", "configMap": {"name": slot}}], "containers": [{
                           "name": "score", "image": args.image, "imagePullPolicy": "Never",
                           "env": [{"name": "MODEL_SHA256", "value": digest}], "volumeMounts": [
                               {"name": "model", "mountPath": "/models", "readOnly": True}],
                           "readinessProbe": {"httpGet": {"path": "/ready", "port": 8080}, "periodSeconds": 1}}]}}
                apply({"apiVersion": "apps/v1", "kind": "Deployment", "metadata": {"name": slot},
                       "spec": {"replicas": 1, "selector": {"matchLabels": labels}, "template": pod}})
                apply(service("direct-" + slot, slot))
            for slot in ("blue", "green"):
                kube("rollout", "status", "deployment/" + slot, "--timeout=90s")
            apply(service("default-score", "blue"))
            kube("run", "probe", "--image=" + args.image, "--image-pull-policy=Never", "--restart=Never", "--command", "--", "sleep", "900")
            kube("wait", "--for=condition=Ready", "pod/probe", "--timeout=90s")
            assert kube("get", "service", "default-score", "-o", "jsonpath={.spec.type}") == "ClusterIP"
            # Submit the same request as the hosted rollouts, across real in-cluster Services.
            def probe(slot):
                host = "direct-" + slot if slot else "default-score"
                script = ("import urllib.request; r=urllib.request.Request('http://" + host +
                          "/score',data=b'{\"loadPercent\":50}',headers={'Content-Type':'application/json'}); "
                          "print(urllib.request.urlopen(r,timeout=4).read().decode())")
                return json.loads(kube("exec", "probe", "--", "python", "-c", script))

            def route(slot):
                apply(service("default-score", slot))

            def current():
                return kube("get", "svc", "default-score", "-o", "jsonpath={.spec.selector.slot}")

            check(probe, None, "blue", attempts=10)
            broken_status = kube("exec", "deploy/broken", "--", "python", "-c",
                "import http.client; c=http.client.HTTPConnection('localhost',8080); c.request('GET','/ready'); print(c.getresponse().status)")
            assert broken_status == "503"
            try:
                shift(current, "green", lambda slot: probe("broken") if slot == "green" else probe(slot), route)
            except RuntimeError:
                pass
            else:
                raise AssertionError("Promoted an unready candidate")
            assert current() == "blue"
            shift(current, "green", probe, route)
            assert current() == "green" and probe(None) == EXPECTED["green"]
            shift(current, "blue", probe, route)
            assert current() == "blue" and probe(None) == EXPECTED["blue"]
            print("Private service served 110 kW, rejected invalid artifact, promoted 112 kW and rolled back to 110 kW.")
    finally:
        kube("delete", "namespace", ns, "--wait=false")


if __name__ == "__main__":
    main()
