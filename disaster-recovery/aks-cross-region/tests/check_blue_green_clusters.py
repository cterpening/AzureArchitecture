"""Exercise the release gate over local TLS and the real Services on two test clusters."""
import argparse
from contextlib import ExitStack
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import socket
import ssl
import subprocess
import sys
import tempfile
from threading import Thread
from unittest.mock import patch

EXAMPLE = Path(__file__).resolve().parents[1] / "examples" / "blue-green"
sys.path.insert(0, str(EXAMPLE))
import release


def handler(kubeconfig, allowed_hosts, namespace):
    class ServiceProxy(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.headers.get("Host") not in allowed_hosts or self.headers["Host"] != self.connection.requested_name:
                self.send_error(421)
                return
            uri = f"/api/v1/namespaces/{namespace}/services/http:release-check:http/proxy{self.path}"
            result = subprocess.run(["kubectl", "--kubeconfig", kubeconfig, "--request-timeout=5s", "get", "--raw", uri],
                                    capture_output=True)
            if result.returncode:
                self.send_error(503)
                return
            self.send_response(200)
            self.end_headers()
            self.wfile.write(result.stdout)

        def log_message(self, *args):
            pass

    return ServiceProxy


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--blue", type=Path, required=True, help="Isolated blue cluster kubeconfig")
    parser.add_argument("--green", type=Path, required=True, help="Isolated green cluster kubeconfig")
    parser.add_argument("--namespace", default="release-lab")
    parser.add_argument("--openssl", default="openssl")
    args = parser.parse_args()
    route = json.loads((EXAMPLE / "route.example.json").read_text())
    stable = route["record_name"] + "." + route["zone"]
    addresses = {}
    versions = {}
    with ExitStack() as stack:
        temp = Path(stack.enter_context(tempfile.TemporaryDirectory()))
        cert, key = temp / "test.pem", temp / "test.key"
        names = ",".join("DNS:" + host for host in (stable, route["blue_target"], route["green_target"]))
        subprocess.run([args.openssl, "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1", "-subj",
                        "/CN=release-check.test", "-addext", "subjectAltName=" + names, "-keyout", str(key),
                        "-out", str(cert)], check=True, stderr=subprocess.PIPE)
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(cert, key)
        context.set_servername_callback(lambda conn, name, ctx: setattr(conn, "requested_name", name))
        for slot, kubeconfig in (("blue", args.blue), ("green", args.green)):
            info = subprocess.check_output(["kubectl", "--kubeconfig", kubeconfig, "version", "-o", "json"])
            versions[slot] = json.loads(info)["serverVersion"]["gitVersion"]
            target = route[slot + "_target"]
            server = ThreadingHTTPServer(("127.0.0.1", 0), handler(kubeconfig, {stable, target}, args.namespace))
            server.socket = context.wrap_socket(server.socket, server_side=True)
            thread = Thread(target=server.serve_forever, daemon=True)
            thread.start()
            stack.callback(server.server_close)
            stack.callback(thread.join)
            stack.callback(server.shutdown)
            addresses[target] = server.server_address

        connect = socket.create_connection

        def dial(address, *args, **kwargs):
            target, port = address
            assert port == 443 and target in addresses, address
            return connect(addresses[target], *args, **kwargs)

        with patch("socket.create_connection", side_effect=dial), patch.dict("os.environ", {"SSL_CERT_FILE": str(cert)}):
            for slot, expected in (("blue", "v1"), ("green", "v2"), ("blue", "v1")):
                tf = release.proposal(route, slot, expected, "terraform")["release_dns"]
                arm = release.proposal(route, slot, expected, "bicep")["parameters"]["releaseDns"]["value"]
                assert tf["active_slot"] == arm["activeSlot"] == slot
                assert tf[slot + "_target"] == arm[slot + "Target"] == route[slot + "_target"]
            try:
                release.proposal(route, "green", "v1", "terraform")
            except ValueError as error:
                assert "did not serve expected" in str(error)
            else:
                raise AssertionError("Allowed the wrong release")
            try:
                release.read_json(route["blue_target"], "/health", "different.example.test")
            except ssl.SSLCertVerificationError:
                pass
            else:
                raise AssertionError("Accepted a certificate for a different name")
    print(f"Blue {versions['blue']} and green {versions['green']} served blue/v1, green/v2 and rollback blue/v1.")


if __name__ == "__main__":
    main()
