"""Exercise Key Vault REST enrollment, the CA command adapter and a TLS consumer on loopback."""
import base64
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import socket
import ssl
import sys
from tempfile import TemporaryDirectory
from threading import Thread
import unittest
from unittest.mock import patch
from urllib.parse import urlsplit

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives.serialization import pkcs7
from cryptography.x509.oid import ExtendedKeyUsageOID, NameOID

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from renew import API, Vault, WindowsCA, public_key, reconcile

DNS = "portal.example.net"
NOW = datetime.now(timezone.utc)
DER = serialization.Encoding.DER
PEM = serialization.Encoding.PEM


def encode(data):
    return base64.urlsafe_b64encode(data).decode().rstrip("=")


def start_ca():
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    subject = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "Local Test CA")])
    root = (x509.CertificateBuilder().subject_name(subject).issuer_name(subject).public_key(key.public_key())
            .serial_number(x509.random_serial_number()).not_valid_before(NOW - timedelta(days=1))
            .not_valid_after(NOW + timedelta(days=365)).add_extension(x509.BasicConstraints(True, 0), critical=True)
            .add_extension(x509.KeyUsage(False, False, False, False, False, True, True, False, False), critical=True)
            .add_extension(x509.SubjectKeyIdentifier.from_public_key(key.public_key()), critical=False).sign(key, hashes.SHA256()))
    return key, root


class LocalCA:
    def __init__(self):
        self.key, self.root = start_ca()
        self.mode = "issue"
        self.days = 100

    def certreq(self, args, **kwargs):
        assert args[:7] == ["certreq.exe", "-q", "-binary", "-submit", "-config", "ca01\\Example CA", "-attrib"]
        assert args[7] == "CertificateTemplate:ServerTLS"
        if self.mode == "unavailable":
            return type("Process", (), {"returncode": 1})()
        req, leaf_file, chain_file = [Path(p) for p in args[8:]]
        csr = x509.load_pem_x509_csr(req.read_bytes())
        public = self.key.public_key() if self.mode == "wrong-key" else csr.public_key()
        leaf = (x509.CertificateBuilder().subject_name(csr.subject).issuer_name(self.root.subject).public_key(public)
                .serial_number(x509.random_serial_number()).not_valid_before(NOW - timedelta(days=1))
                .not_valid_after(NOW + timedelta(days=self.days)).add_extension(x509.BasicConstraints(False, None), critical=True)
                .add_extension(csr.extensions.get_extension_for_class(x509.SubjectAlternativeName).value, critical=False)
                .add_extension(x509.KeyUsage(True, False, True, False, False, False, False, False, False), critical=True)
                .add_extension(x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH]), critical=False)
                .add_extension(x509.AuthorityKeyIdentifier.from_issuer_public_key(self.key.public_key()), critical=False)
                .sign(self.key, hashes.SHA256()))
        leaf_file.write_bytes(leaf.public_bytes(DER))
        chain_file.write_bytes(pkcs7.serialize_certificates([leaf, self.root], DER))
        return type("Process", (), {"returncode": 0})()


@contextmanager
def vault_service():
    state = {"versions": [], "pending": None, "requests": []}

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def respond(self, status, value):
            self.send_response(status)
            self.end_headers()
            self.wfile.write(json.dumps(value).encode())

        def do_GET(self):
            path = urlsplit(self.path)
            assert path.query == "api-version=" + API and self.headers["Authorization"] == "Bearer test"
            if path.path == "/certificates/tls/pending":
                pending = state["pending"]
                return self.respond(200, pending["operation"]) if pending else self.respond(404, {})
            assert path.path == "/certificates/tls"
            return self.respond(200, state["versions"][-1][0]) if state["versions"] else self.respond(404, {})

        def do_POST(self):
            path = urlsplit(self.path)
            assert path.query == "api-version=" + API and self.headers["Authorization"] == "Bearer test"
            body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            state["requests"].append((path.path, body))
            if path.path == "/certificates/tls/create":
                assert not state["pending"]
                if state["versions"]:
                    assert body == {}
                    policy = state["versions"][-1][0]["policy"]
                else:
                    policy = body["policy"]
                    assert policy["key_props"]["reuse_key"] is False and policy["issuer"]["name"] == "Unknown"
                key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
                csr = (x509.CertificateSigningRequestBuilder().subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, DNS)]))
                       .add_extension(x509.SubjectAlternativeName([x509.DNSName(DNS)]), critical=False).sign(key, hashes.SHA256()))
                op = {"status": "inProgress", "issuer": {"name": "Unknown"}, "csr": encode(csr.public_bytes(DER))}
                state["pending"] = {"key": key, "operation": op, "policy": policy}
                return self.respond(202, op)
            assert path.path == "/certificates/tls/pending/merge"
            assert len(body["x5c"]) == 1
            leaf = x509.load_der_x509_certificate(base64.b64decode(body["x5c"][0]))
            pending = state["pending"]
            cert_id = len(state["versions"]) + 1
            assert leaf.public_key() == pending["key"].public_key()
            public = {"id": f"https://vault.test/certificates/tls/v{cert_id}", "sid": f"https://vault.test/secrets/tls/v{cert_id}",
                      "policy": pending["policy"], "cer": encode(leaf.public_bytes(DER)), "attributes": {"enabled": True}}
            state["versions"].append((public, leaf, pending["key"]))
            state["pending"] = None
            self.respond(200, public)

    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield Vault(f"http://127.0.0.1:{server.server_port}", "tls", "test"), state
        finally:
            server.shutdown()
            thread.join()


def handshake(version, trust):
    _, cert, key = version
    with TemporaryDirectory() as tmp:
        path = Path(tmp)
        (path / "leaf.pem").write_bytes(cert.public_bytes(PEM))
        (path / "key.pem").write_bytes(key.private_bytes(PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))
        server = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        server.load_cert_chain(path / "leaf.pem", path / "key.pem")
        client = ssl.create_default_context(cadata=trust.public_bytes(PEM).decode())
        with socket.socket() as listener:
            listener.bind(("127.0.0.1", 0))
            listener.listen(1)

            def serve():
                conn, _ = listener.accept()
                with server.wrap_socket(conn, server_side=True) as tls:
                    tls.sendall(b"ready")

            thread = Thread(target=serve, daemon=True)
            thread.start()
            with socket.create_connection(listener.getsockname(), timeout=5) as conn, client.wrap_socket(conn, server_hostname=DNS) as tls:
                assert tls.recv(5) == b"ready"
                result = x509.load_der_x509_certificate(tls.getpeercert(binary_form=True)).serial_number
            thread.join(5)
            return result


class RenewalTest(unittest.TestCase):
    def test_initial_failure_retry_handoff(self):
        ca = LocalCA()
        issuer = WindowsCA("ca01\\Example CA", "ServerTLS")
        with vault_service() as (vault, state), patch("renew.subprocess.run", side_effect=ca.certreq):
            first = reconcile(vault, issuer, DNS, 30, ca.root, NOW)
            serial1 = handshake(state["versions"][-1], ca.root)
            self.assertTrue(first["secretId"].endswith("/v1"))
            self.assertEqual(reconcile(vault, issuer, DNS, 30, ca.root, NOW)["state"], "current")
            future = NOW + timedelta(days=80)
            ca.mode = "unavailable"
            with self.assertRaisesRegex(RuntimeError, "did not return"):
                reconcile(vault, issuer, DNS, 30, ca.root, future)
            csr = state["pending"]["operation"]["csr"]
            self.assertEqual(handshake(state["versions"][-1], ca.root), serial1)
            ca.mode = "wrong-key"
            with self.assertRaisesRegex(ValueError, "does not match"):
                reconcile(vault, issuer, DNS, 30, ca.root, future)
            self.assertEqual(state["pending"]["operation"]["csr"], csr)
            ca.mode, ca.days = "issue", 190
            second = reconcile(vault, issuer, DNS, 30, ca.root, future)
            self.assertTrue(second["secretId"].endswith("/v2"))
            self.assertEqual(first["consumerSecretUri"], second["consumerSecretUri"])
            self.assertNotEqual(handshake(state["versions"][-1], ca.root), serial1)
            self.assertEqual(len(state["versions"]), 2)
            self.assertEqual(sum(path.endswith("create") for path, _ in state["requests"]), 2)
            self.assertEqual(sum(path.endswith("merge") for path, _ in state["requests"]), 2)
            self.assertEqual(reconcile(vault, issuer, DNS, 30, ca.root, future)["state"], "current")


if __name__ == "__main__":
    unittest.main()
