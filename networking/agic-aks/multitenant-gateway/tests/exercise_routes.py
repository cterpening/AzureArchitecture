"""Exercise the deployment's listeners, routes and RBAC against Envoy Gateway in a local kind cluster."""
from copy import deepcopy
import json
import socket
import subprocess
import time

from check_gateway import EDGE, GROUPS, run


def eventually(check, description, timeout=150):
    until = time.monotonic() + timeout
    while time.monotonic() < until:
        if check():
            return
        time.sleep(1)
    raise AssertionError(f"Timed out waiting for {description}")


def exercise(work, kubeconfig, rendered, openssl):
    kubectl = ["kubectl", "--kubeconfig", str(kubeconfig)]
    assert run(kubectl + ["config", "current-context"]).strip().startswith("kind-"), "Supply a disposable local kind cluster"
    for ns in [EDGE, *GROUPS]:
        assert not run(kubectl + ["get", "namespace", ns, "--ignore-not-found", "-o", "name"]).strip(), f"Use a fresh cluster; {ns} exists"

    def apply(*objects):
        result = subprocess.run(kubectl + ["apply", "-f", "-"], input=json.dumps({"apiVersion": "v1", "kind": "List", "items": objects}),
                                text=True, capture_output=True)
        assert result.returncode == 0, result.stdout + result.stderr

    def status(ns, resource, condition, value, reason=None):
        item = json.loads(run(kubectl + ["get", "httproute", resource, "-n", ns, "-o", "json"]))
        return any(c["type"] == condition and c["status"] == value and (reason is None or c["reason"] == reason)
                   for parent in item.get("status", {}).get("parents", []) for c in parent["conditions"])

    apply({"apiVersion": "v1", "kind": "Namespace", "metadata": {"name": EDGE}},
          {"apiVersion": "gateway.networking.k8s.io/v1", "kind": "GatewayClass", "metadata": {"name": "kind-envoy"},
           "spec": {"controllerName": "gateway.envoyproxy.io/gatewayclass-controller"}},
          {"apiVersion": "gateway.envoyproxy.io/v1alpha1", "kind": "EnvoyProxy", "metadata": {"name": "local", "namespace": EDGE},
           "spec": {"provider": {"type": "Kubernetes", "kubernetes": {"envoyService": {"type": "ClusterIP"}}}}})
    docs = deepcopy(rendered)
    gateway, = [d for d in docs if d["kind"] == "Gateway"]
    gateway["metadata"].pop("annotations")
    gateway["spec"].pop("addresses")
    gateway["spec"]["gatewayClassName"] = "kind-envoy"
    gateway["spec"]["infrastructure"] = {"parametersRef": {"group": "gateway.envoyproxy.io", "kind": "EnvoyProxy", "name": "local"}}
    listeners = gateway["spec"]["listeners"]
    for listener in listeners:
        ns, host = listener["name"], listener["hostname"]
        key, cert = work / f"{ns}.key", work / f"{ns}.crt"
        run([openssl, "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1", "-keyout", str(key), "-out", str(cert),
             "-subj", "/CN=" + host, "-addext", "subjectAltName=DNS:" + host])
        run(kubectl + ["-n", EDGE, "create", "secret", "tls", listener["tls"]["certificateRefs"][0]["name"],
                       "--key", str(key), "--cert", str(cert)])
    # Azure forwards from its dedicated subnet. Envoy's local data plane uses a Kubernetes namespace.
    # Preserve the production NetworkPolicy and add the local gateway as a second permitted source.
    for item in docs:
        if item["kind"] == "NetworkPolicy":
            item["spec"]["ingress"][0]["from"].append({"namespaceSelector": {"matchLabels": {"kubernetes.io/metadata.name": "envoy-gateway-system"}}})
    apply(*(d for d in docs if d["kind"] == "Namespace"))
    apply(*(d for d in docs if d["kind"] not in ["Namespace", "WebApplicationFirewallPolicy"]))
    for ns in GROUPS:
        run(kubectl + ["-n", ns, "rollout", "status", "deployment/app", "--timeout=150s"])
        eventually(lambda: status(ns, "app", "Accepted", "True") and status(ns, "app", "ResolvedRefs", "True"), ns + " ingress")
    run(kubectl + ["-n", EDGE, "wait", "gateway/shared", "--for=condition=Programmed", "--timeout=150s"])

    def authorization(ns, target, verb, allowed):
        target_ns, resource = target
        args = kubectl + ["auth", "can-i", verb, resource, "-n", target_ns, "--as=test-user", "--as-group=" + GROUPS[ns]]
        result = subprocess.run(args, text=True, capture_output=True)
        assert result.stdout.strip() == ("yes" if allowed else "no"), (args, result.stdout, result.stderr)

    for ns, other in [("tenant-a", "tenant-b"), ("tenant-b", "tenant-a")]:
        authorization(ns, (ns, "httproutes.gateway.networking.k8s.io/app"), "patch", True)
        authorization(ns, (other, "httproutes.gateway.networking.k8s.io/app"), "patch", False)
        authorization(ns, (ns, "referencegrants.gateway.networking.k8s.io"), "create", False)
        authorization(ns, (EDGE, "gateways.gateway.networking.k8s.io/shared"), "patch", False)
        authorization(ns, (EDGE, "secrets"), "list", False)

    # These two fixtures ask the controller to evaluate disallowed attachment and backend references.
    source = next(d for d in docs if d["kind"] == "HTTPRoute" and d["metadata"]["namespace"] == "tenant-a")
    wrong_listener = deepcopy(source)
    wrong_listener["metadata"]["name"] = "wrong-listener"
    wrong_listener["spec"]["parentRefs"][0]["sectionName"] = "tenant-b"
    wrong_listener["spec"]["hostnames"] = ["b.example.com"]
    wrong_listener["spec"]["rules"][0]["matches"] = [{"path": {"type": "Exact", "value": "/other-listener"}}]
    wrong_backend = deepcopy(source)
    wrong_backend["metadata"]["name"] = "wrong-backend"
    wrong_backend["spec"]["rules"][0]["matches"] = [{"path": {"type": "Exact", "value": "/other-backend"}}]
    wrong_backend["spec"]["rules"][0]["backendRefs"][0]["namespace"] = "tenant-b"
    apply(wrong_listener, wrong_backend)
    eventually(lambda: status("tenant-a", "wrong-listener", "Accepted", "False", "NotAllowedByListeners"), "namespace selector rejection")
    eventually(lambda: status("tenant-a", "wrong-backend", "ResolvedRefs", "False", "RefNotPermitted"), "ungranted reference rejection")

    selector = "gateway.envoyproxy.io/owning-gateway-name=shared,gateway.envoyproxy.io/owning-gateway-namespace=" + EDGE
    svcs = json.loads(run(kubectl + ["-n", "envoy-gateway-system", "get", "svc", "-l", selector, "-o", "json"]))
    svc, = svcs["items"]
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    log = work / "portforward.log"
    with log.open("w") as out:
        forward = subprocess.Popen(kubectl + ["-n", "envoy-gateway-system", "port-forward", "svc/" + svc["metadata"]["name"], f"{port}:443"],
                                   stdout=out, stderr=out)
        try:
            eventually(lambda: "Forwarding from" in log.read_text(), "TLS port-forward", 30)

            def request(host, path, certificate):
                args = ["curl", "--silent", "--show-error", "--noproxy", "*", "--resolve", f"{host}:{port}:127.0.0.1",
                        "--cacert", str(work / certificate), "--connect-timeout", "3", "--max-time", "5",
                        "--write-out", "\n%{http_code}", f"https://{host}:{port}{path}"]
                return subprocess.run(args, text=True, capture_output=True)

            # Wait for data-plane programming and backend health after the route conditions have converged.
            for ns, host in [("tenant-a", "a.example.com"), ("tenant-b", "b.example.com")]:
                eventually(lambda: request(host, "/", ns + ".crt").stdout.strip() == ns + "\n200", ns + " TLS response")
            assert request("a.example.com", "/", "tenant-b.crt").returncode != 0
            denied = request("a.example.com", "/other-backend", "tenant-a.crt").stdout
            assert denied.strip().endswith("500") and "tenant-b" not in denied, denied
            denied = request("b.example.com", "/other-listener", "tenant-b.crt").stdout
            assert denied.strip().endswith("404") and "tenant-a" not in denied, denied
        finally:
            forward.terminate()
            forward.wait(timeout=15)
    print("Verified two TLS hostnames, independent certificates, 10 tenant RBAC decisions, denied listener attachment and denied cross-namespace backend routing through Envoy Gateway.")
