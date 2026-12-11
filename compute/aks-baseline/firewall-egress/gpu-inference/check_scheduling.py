"""Exercise the real Kubernetes scheduler in a disposable kind cluster with a synthetic GPU node."""
import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import subprocess
import time
import uuid


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kubeconfig", required=True)
    parser.add_argument("--context", required=True)
    args = parser.parse_args()
    if not args.context.startswith("kind-"):
        parser.error("Select an isolated kind context.")
    command = ["kubectl", "--kubeconfig", args.kubeconfig, "--context", args.context]

    def kubectl(*words, body=None):
        return subprocess.run([*command, *words], input=None if body is None else json.dumps(body),
                              text=True, check=True, stdout=subprocess.PIPE).stdout

    def wait_for(get, expected, description):
        deadline = time.monotonic() + 65
        while time.monotonic() < deadline:
            if expected(get()):
                return
            time.sleep(1)
        raise RuntimeError(f"Timed out waiting for {description}. Last observed: {get()}")

    namespace = "gpu-inference"
    if kubectl("get", "namespace", namespace, "--ignore-not-found", "-o", "name").strip():
        parser.error("The test needs its own gpu-inference namespace.")
    node = "gpu-fixture-" + uuid.uuid4().hex[:8]
    fixture = {
        "apiVersion": "v1", "kind": "Node",
        "metadata": {"name": node, "labels": {"accelerator": "nvidia-gpu", "kubernetes.io/os": "linux"}},
        "spec": {"taints": [{"key": "nvidia.com/gpu", "value": "true", "effect": "NoSchedule"}]},
    }
    def node_status(capacity):
        resources = {"cpu": "4", "memory": "8Gi", "pods": "32", "nvidia.com/gpu": str(capacity)}
        now = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        return {"status": {"capacity": resources, "allocatable": resources, "conditions": [{
            "type": "Ready", "status": "True", "lastHeartbeatTime": now, "lastTransitionTime": now,
        }]}}

    kubectl("create", "-f", "-", body=fixture)
    try:
        kubectl("patch", "node", node, "--subresource=status", "--type=merge", "-p", json.dumps(node_status(0)))
        kubectl("create", "namespace", namespace, "--save-config")
        try:
            kubectl("apply", "-k", str(Path(__file__).resolve().parent))
            pods = json.loads(kubectl("-n", namespace, "get", "deployment", "xor-model", "-o", "json"))
            service = json.loads(kubectl("-n", namespace, "get", "service", "xor-model", "-o", "json"))
            assert service["spec"]["selector"] == pods["spec"]["selector"]["matchLabels"]
            pod = pods["spec"]["template"]["spec"]
            assert pod["containers"][0]["resources"]["requests"]["nvidia.com/gpu"] == "1"
            assert pod["containers"][0]["resources"]["limits"]["nvidia.com/gpu"] == "1"

            def model_pods():
                return json.loads(kubectl("-n", namespace, "get", "pods", "-l", "app=xor-model", "-o", "json"))["items"]

            def insufficient_gpu(items):
                return any("Insufficient nvidia.com/gpu" in condition.get("message", "")
                           for item in items for condition in item["status"].get("conditions", []))

            wait_for(model_pods, insufficient_gpu, "GPU capacity rejection")
            print("Zero GPU capacity prevented scheduling.")
            kubectl("patch", "node", node, "--subresource=status", "--type=merge", "-p", json.dumps(node_status(2)))
            wait_for(model_pods, lambda items: any(p["spec"].get("nodeName") == node for p in items), "GPU node placement")
            print("The scheduler bound the deployed model to the labeled, tainted GPU fixture.")

            pod.pop("tolerations")
            kubectl("create", "-n", namespace, "-f", "-", body={
                "apiVersion": "v1", "kind": "Pod", "metadata": {"name": "missing-toleration"}, "spec": pod,
            })
            def rejection():
                item = json.loads(kubectl("-n", namespace, "get", "pod", "missing-toleration", "-o", "json"))
                return " ".join(c.get("message", "") for c in item["status"].get("conditions", []))
            wait_for(rejection, lambda message: "untolerated taint" in message or "didn't tolerate" in message, "taint rejection")
            print("A second model with no matching toleration remained unscheduled.")
        finally:
            kubectl("delete", "namespace", namespace, "--wait=false")
    finally:
        kubectl("delete", "node", node, "--wait=false")


if __name__ == "__main__":
    main()
