"""Run the workload and positive and negative controls in an explicitly named disposable kind cluster with a NetworkPolicy CNI."""
import argparse
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from workload import render

READER = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
RELEASE = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
CALL = """import json, sys, urllib.error, urllib.request
url, expected = sys.argv[1], int(sys.argv[2])
body = [{'account':'cash','minor_units':12500}, {'account':'settlement','minor_units':-12500}]
if expected == 422:
    body[1]['minor_units'] = -10
request = urllib.request.Request(url, data=json.dumps(body).encode(), headers={'Content-Type':'application/json'})
try:
    with urllib.request.urlopen(request, timeout=3) as result:
        response=json.load(result)
        assert expected == 200 and response['credit_minor_units'] == 12500 and response['entries'] == 2, response
        print(response['sha256'])
except urllib.error.HTTPError as exc:
    if exc.code != expected: raise
    print(exc.code)
except (TimeoutError, OSError):
    if expected != 0: raise
    print('connection blocked')
"""


def exercise(config, context, image):
    if not context.startswith("kind-"):
        raise ValueError("Use an isolated kind cluster for the local fixture.")
    def k(*args, stdin=None, check=True):
        proc = subprocess.run(["kubectl", "--kubeconfig", str(config), "--context", context, *args],
                              input=stdin, text=True, capture_output=True, timeout=150)
        if check and proc.returncode:
            raise RuntimeError(proc.stderr + proc.stdout)
        return proc

    resources = render(image, READER, RELEASE)
    k("apply", "-f", "-", stdin=json.dumps(resources))
    k("-n", "fsi-clearing", "rollout", "status", "deployment/reconciler", "--timeout=100s")
    k("apply", "-f", "-", stdin=json.dumps({"apiVersion": "v1", "kind": "Namespace", "metadata": {"name": "fsi-probe"}}))
    def start(name, namespace, label):
        pod = {"apiVersion": "v1", "kind": "Pod", "metadata": {"name": name, "namespace": namespace, "labels": {"app": label}},
               "spec": {"automountServiceAccountToken": False, "securityContext": {"runAsNonRoot": True, "seccompProfile": {"type": "RuntimeDefault"}},
                        "containers": [{"name": "client", "image": image, "command": ["python", "-m", "http.server", "8081"],
                                        "securityContext": {"allowPrivilegeEscalation": False, "readOnlyRootFilesystem": True, "capabilities": {"drop": ["ALL"]}}}]}}
        k("apply", "-f", "-", stdin=json.dumps(pod))
        k("-n", namespace, "wait", "--for=condition=Ready", "pod/" + name, "--timeout=75s")
    start("authorized", "fsi-gateway", "settlement-gateway")
    start("wrong-label", "fsi-gateway", "unrelated")
    start("wrong-project", "fsi-probe", "settlement-gateway")
    address = k("-n", "fsi-clearing", "get", "svc", "reconciler", "-o", "jsonpath={.spec.clusterIP}").stdout
    gateway = k("-n", "fsi-gateway", "get", "pod", "authorized", "-o", "jsonpath={.status.podIP}").stdout
    url = f"http://{address}:8080/reconcile"
    def call(namespace, name, status):
        return k("-n", namespace, "exec", name, "--", "python", "-c", CALL, url, str(status)).stdout.strip()
    digest = call("fsi-gateway", "authorized", 200)
    call("fsi-gateway", "authorized", 422)
    call("fsi-gateway", "wrong-label", 0)
    call("fsi-probe", "wrong-project", 0)
    def connect(namespace, pod, expected):
        program = """import socket,sys
try:
    socket.create_connection((sys.argv[1],8081),timeout=3).close()
    assert sys.argv[2]=='permitted'
except (OSError,TimeoutError):
    if sys.argv[2]!='blocked': raise
"""
        k("-n", namespace, "exec", pod, "--", "python", "-c", program, gateway, expected)
    connect("fsi-probe", "wrong-project", "permitted")
    connect("fsi-clearing", "deploy/reconciler", "blocked")
    for group, verb, resource, expected in [
        (READER, "get", "configmap/clearing-release", "yes"), (READER, "get", "secret/settlement-key", "no"),
        (READER, "patch", "deployment/reconciler", "no"), (RELEASE, "patch", "deployment/reconciler", "yes"),
        (RELEASE, "patch", "deployment/unrelated", "no")]:
        result = k("-n", "fsi-clearing", "auth", "can-i", verb, resource, "--as=fixture",
                   "--as-group=" + group, "--as-group=system:authenticated", check=False)
        if result.stdout.strip() != expected:
            raise AssertionError((group, verb, resource, expected, result.stdout, result.stderr))
    print(json.dumps({"balanced_receipt": digest, "credit_minor_units": 12500, "unbalanced_http": 422,
                      "denied_ingress": 2, "denied_egress": 1, "rbac_decisions": 5}))


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--kubeconfig", type=Path, required=True)
    p.add_argument("--context", required=True)
    p.add_argument("--image", required=True)
    a = p.parse_args()
    exercise(a.kubeconfig, a.context, a.image)
