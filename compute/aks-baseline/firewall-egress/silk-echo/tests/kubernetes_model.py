"""Optional rollout of the scoring image through a real local Kubernetes Service."""
import json
import os
from pathlib import Path
import socket
import subprocess
import time
from uuid import uuid4

import requests


def check_cluster(stack, files, root, lab, receipt, history):
    kind = os.environ["SILK_KIND"]
    name = "silk-" + uuid4().hex[:8]
    image = os.environ.get("SILK_INFERENCE_IMAGE", "silk-inference:local")
    kubeconfig = str(files / "kubeconfig")
    def run(*args, data=None):
        result = subprocess.run(args, input=data, capture_output=True, encoding="utf-8", errors="replace", timeout=240)
        if result.returncode:
            raise RuntimeError(result.stderr.strip() or result.stdout.strip())
        return result.stdout.strip()

    stack.callback(lambda: subprocess.run([kind, "delete", "cluster", "--name", name], capture_output=True))
    run(kind, "create", "cluster", "--name", name, "--image", os.environ.get("KIND_NODE_IMAGE", "kindest/node:v1.37.0"),
        "--kubeconfig", kubeconfig, "--wait", "120s")
    run(kind, "load", "docker-image", image, "--name", name)
    def k(*args, data=None):
        return run("kubectl", "--kubeconfig", kubeconfig, *args, data=data)
    k("label", "node", name + "-control-plane", "workload=silk-inference")
    k("create", "namespace", "silk")
    run("docker", "network", "connect", "kind", lab.nodes[1])
    clone_ip = run("docker", "inspect", "--format", "{{(index .NetworkSettings.Networks \"kind\").IPAddress}}", lab.nodes[1])
    service = {"apiVersion": "v1", "kind": "Service", "metadata": {"name": "clone"},
               "spec": {"ports": [{"name": "sql", "port": 1433, "protocol": "TCP"}]}}
    sliced = {"apiVersion": "discovery.k8s.io/v1", "kind": "EndpointSlice",
              "metadata": {"name": "pilot-clone", "labels": {"kubernetes.io/service-name": "clone"}},
              "addressType": "IPv4", "ports": [{"name": "sql", "port": 1433, "protocol": "TCP"}],
              "endpoints": [{"addresses": [clone_ip], "conditions": {"ready": True}}]}
    k("-n", "silk", "apply", "-f", "-", data=json.dumps({"apiVersion": "v1", "kind": "List", "items": [service, sliced]}))
    (files / "receipt.json").write_text(json.dumps(receipt))
    (files / "history.json").write_text(json.dumps(history))
    k("-n", "silk", "create", "configmap", "silk-inference-config", f"--from-file=receipt.json={files / 'receipt.json'}",
      f"--from-file=history.json={files / 'history.json'}", f"--from-file=sql-ca.pem={lab.ca}")
    (files / "reader").write_text(lab.reader)
    k("-n", "silk", "create", "secret", "generic", "clone-reader", "--from-literal=CLONE_SQL_DNS=clone.silk.svc.cluster.local",
      "--from-literal=CLONE_READER=pilot_reader", f"--from-file=CLONE_PASSWORD={files / 'reader'}")
    manifest = (root / "workload.yaml").read_text().replace("silk-inference:replace-with-approved-digest", image)
    k("-n", "silk", "apply", "-f", "-", data=manifest)
    try:
        k("-n", "silk", "rollout", "status", "deployment/silk-inference", "--timeout=110s")
    except RuntimeError:
        print(k("-n", "silk", "get", "pods", "-o", "wide"))
        raise
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    tunnel = subprocess.Popen(["kubectl", "--kubeconfig", kubeconfig, "-n", "silk", "port-forward",
                               "svc/silk-inference", f"{port}:8080"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        url = f"http://127.0.0.1:{port}"
        for _ in range(30):
            try:
                if requests.get(url + "/health", timeout=2).ok:
                    break
            except requests.ConnectionError:
                pass
            time.sleep(.3)
        try:
            prediction = requests.post(url + "/predict", json={"sku": "A100"}, timeout=25)
            prediction.raise_for_status()
        except requests.RequestException as exc:
            raise RuntimeError("Kubernetes scoring failed: " + k("-n", "silk", "logs", "deployment/silk-inference")) from exc
        proof = prediction.json()
        assert proof["watermark"] == 1 and proof["stockoutProbability"] > .85 and proof["snapshotId"] == receipt["snapshotId"]
        print("Kubernetes deployment and ClusterIP prediction verified on the labeled node.")
    finally:
        tunnel.terminate()
        tunnel.wait(timeout=10)
