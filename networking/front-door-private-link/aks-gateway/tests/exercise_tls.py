"""Run three verified TLS connections through a local edge adapter and the real Envoy Gateway data plane."""
import contextlib
from copy import deepcopy
import http.client
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import socket
import ssl
import subprocess
import threading
import time

from check_origin import EDGE_HOST, NAMESPACE, ORIGIN_HOST, run

BACKEND = f"workload.{NAMESPACE}.svc.cluster.local"


def until(predicate, label, timeout=150):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if predicate():
            return
        time.sleep(1)
    raise AssertionError("Timed out waiting for " + label)


def certificate(work, cli, label, hostname):
    ca = work / (label + "-ca.pem")
    ca_key = work / (label + "-ca.key")
    key, req, cert = [work / (label + ext) for ext in [".key", ".csr", ".crt"]]
    run([cli, "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1", "-keyout", str(ca_key), "-out", str(ca),
         "-subj", "/CN=Fixture-" + label, "-addext", "basicConstraints=critical,CA:TRUE", "-addext", "keyUsage=critical,keyCertSign,cRLSign"])
    run([cli, "req", "-new", "-newkey", "rsa:2048", "-nodes", "-keyout", str(key), "-out", str(req), "-subj", "/CN=" + hostname])
    ext = work / (label + ".ext")
    ext.write_text(f"subjectAltName=DNS:{hostname}\nextendedKeyUsage=serverAuth\nkeyUsage=critical,digitalSignature,keyEncipherment\nbasicConstraints=critical,CA:FALSE\n")
    run([cli, "x509", "-req", "-in", str(req), "-CA", str(ca), "-CAkey", str(ca_key), "-CAcreateserial", "-days", "1",
         "-extfile", str(ext), "-out", str(cert)])
    return ca, cert, key


def request(port, hostname, trust, path, method="GET"):
    with socket.create_connection(("127.0.0.1", port), timeout=4) as conn:
        with trust.wrap_socket(conn, server_hostname=hostname) as tls:
            tls.sendall(f"{method} {path} HTTP/1.1\r\nHost: {hostname}\r\nConnection: close\r\n\r\n".encode())
            reply = http.client.HTTPResponse(tls, method=method)
            reply.begin()
            return reply.status, reply.read()


def exercise(work, config, manifest, openssl):
    kubectl = ["kubectl", "--kubeconfig", str(config)]
    assert run(kubectl + ["config", "current-context"]).strip().startswith("kind-"), "Use a disposable local kind cluster"
    assert not run(kubectl + ["get", "ns", NAMESPACE, "--ignore-not-found", "-o", "name"]).strip(), "Use a fresh namespace"
    ns = kubectl + ["-n", NAMESPACE]
    run(kubectl + ["create", "ns", NAMESPACE])
    edge_ca, edge_cert, edge_key = certificate(work, openssl, "edge", EDGE_HOST)
    origin_ca, origin_cert, origin_key = certificate(work, openssl, "origin", ORIGIN_HOST)
    workload_ca, workload_cert, workload_key = certificate(work, openssl, "workload", BACKEND)
    for name, cert, key in [("origin-listener-tls", origin_cert, origin_key), ("workload-tls", workload_cert, workload_key)]:
        run(ns + ["create", "secret", "tls", name, "--cert", str(cert), "--key", str(key)])
    run(ns + ["create", "configmap", "workload-ca", "--from-file=ca.crt=" + str(workload_ca)])
    docs = deepcopy(manifest)
    proxy, = [d for d in docs if d["kind"] == "EnvoyProxy"]
    # Only Azure can create the ILB and PLS. Reach the same production listener through a local ClusterIP.
    proxy["spec"]["provider"]["kubernetes"]["envoyService"] = {"type": "ClusterIP"}
    file = work / "objects.json"
    file.write_text(json.dumps({"apiVersion": "v1", "kind": "List", "items": docs}))
    run(ns + ["apply", "-f", str(file)])
    run(ns + ["rollout", "status", "deployment/workload", "--timeout=180s"])
    run(ns + ["wait", "gateway/origin", "--for=condition=Programmed", "--timeout=180s"])
    selector = f"gateway.envoyproxy.io/owning-gateway-name=origin,gateway.envoyproxy.io/owning-gateway-namespace={NAMESPACE}"
    svcs = json.loads(run(kubectl + ["-n", "envoy-gateway-system", "get", "svc", "-l", selector, "-o", "json"]))
    svc, = svcs["items"]
    with socket.socket() as free:
        free.bind(("127.0.0.1", 0))
        port = free.getsockname()[1]

    class Edge(BaseHTTPRequestHandler):
        trusted_origin = ssl.create_default_context(cafile=str(origin_ca))
        origin = ORIGIN_HOST

        def forward(self):
            if self.headers.get("Host") != EDGE_HOST:
                status, data = 404, b""
            elif self.path.endswith("/waf-check"):
                status, data = 403, b""
            else:
                try:
                    status, data = request(port, self.origin, self.trusted_origin, self.path, self.command)
                except (OSError, http.client.HTTPException):
                    status, data = 502, b""
            self.send_response(status)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(data)

        do_GET = do_HEAD = forward

        def log_message(self, *_):
            pass

    def backend_certificate_name(name):
        patch = json.dumps({"spec": {"validation": {"hostname": name}}})
        run(ns + ["patch", "backendtlspolicy", "workload", "--type=merge", "-p", patch])

    def wrong_authority(port, hostname, trust):
        try:
            request(port, hostname, trust, "/catalog")
        except ssl.SSLCertVerificationError:
            return True
        return False

    with contextlib.ExitStack() as cleanup:
        log = work / "forward.log"
        out = cleanup.enter_context(log.open("w"))
        forward = subprocess.Popen(kubectl + ["-n", "envoy-gateway-system", "port-forward", "svc/" + svc["metadata"]["name"], f"{port}:443"],
                                   stdout=out, stderr=out)
        def stop_forward():
            forward.terminate()
            forward.wait(timeout=15)
        cleanup.callback(stop_forward)
        until(lambda: "Forwarding from" in log.read_text(), "origin TLS port", 30)
        edge = ThreadingHTTPServer(("127.0.0.1", 0), Edge)
        tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        tls.load_cert_chain(str(edge_cert), str(edge_key))
        edge.socket = tls.wrap_socket(edge.socket, server_side=True)
        worker = threading.Thread(target=edge.serve_forever, daemon=True)
        worker.start()
        cleanup.callback(edge.server_close)
        cleanup.callback(edge.shutdown)
        client = ssl.create_default_context(cafile=str(edge_ca))
        endpoint = edge.server_port
        def status(path="/catalog", method="GET"):
            return request(endpoint, EDGE_HOST, client, path, method)[0]
        until(lambda: status() == 200, "complete TLS route")
        assert json.loads(request(endpoint, EDGE_HOST, client, "/catalog")[1]) == {"service": "aks-catalog"}
        assert status("/health", "HEAD") == 200 and status("/waf-check") == 403 and status("/other") == 404
        assert wrong_authority(endpoint, EDGE_HOST, ssl.create_default_context(cafile=str(origin_ca)))
        backend_certificate_name("wrong.internal.example.test")
        until(lambda: status() == 503, "Envoy rejecting the backend TLS name")
        backend_certificate_name(BACKEND)
        until(lambda: status() == 200, "restored backend TLS name")
        run(ns + ["scale", "deployment/workload", "--replicas=0"])
        until(lambda: status("/health", "HEAD") in [500, 502, 503] and status() in [500, 502, 503], "unhealthy origin")
        run(ns + ["scale", "deployment/workload", "--replicas=2"])
        run(ns + ["rollout", "status", "deployment/workload", "--timeout=120s"])
        until(lambda: status("/health", "HEAD") == 200 and status() == 200, "recovered origin")
        assert wrong_authority(port, ORIGIN_HOST, ssl.create_default_context(cafile=str(edge_ca)))
        Edge.origin = "unmatched-origin.example.test"
        assert status() == 502
    print("Verified client, origin and backend TLS trust, rejected names and CAs, local WAF-path denial, healthy/unhealthy HEAD probes, recovery and both workload replicas.")
