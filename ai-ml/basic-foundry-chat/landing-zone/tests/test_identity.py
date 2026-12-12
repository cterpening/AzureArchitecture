"""Exercise the real managed identity client over HTTP and a TLS-protected agent endpoint."""
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import secrets
import socket
import ssl
import sys
import tempfile
from threading import Thread
import time
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit
from uuid import uuid4

from azure.identity import ManagedIdentityCredential
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import NameOID
import jwt
import requests

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "app"))
from web import PublishedAgent, create_app

HOST = "fixture.services.ai.azure.com"
APP = "/api/projects/workload/applications/chat/protocols/openai"
AUD = "https://ai.azure.com"
ISSUER = "https://fixture.invalid/tenant/"


class Proof(unittest.TestCase):
    def test_users_and_workloads_have_separate_boundaries(self):
        caller, stranger = str(uuid4()), str(uuid4())
        oids = {caller: str(uuid4()), stranger: str(uuid4())}
        key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        header = secrets.token_urlsafe(24)
        seen = []

        class API(BaseHTTPRequestHandler):
            def log_message(self, *args):
                pass

            def send(self, status, data):
                payload = json.dumps(data).encode()
                self.send_response(status)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(payload)))
                self.end_headers()
                self.wfile.write(payload)

            def do_GET(self):
                query = parse_qs(urlsplit(self.path).query)
                client = query.get("client_id", [None])[0]
                resource = query.get("resource", [""])[0].rstrip("/")
                if self.headers.get("X-IDENTITY-HEADER") != header or client not in oids or resource != AUD:
                    return self.send(400, {"error": "invalid_request"})
                now = int(time.time())
                token = jwt.encode({"oid": oids[client], "appid": client, "aud": resource, "iss": ISSUER,
                                    "iat": now, "nbf": now - 1, "exp": now + 600}, key, algorithm="RS256")
                self.send(200, {"access_token": token, "token_type": "Bearer", "expires_on": str(now + 600),
                                "resource": resource, "client_id": client})

            def do_POST(self):
                resource = urlsplit(self.path)
                try:
                    claims = jwt.decode(self.headers["Authorization"].removeprefix("Bearer "), key.public_key(),
                                        algorithms=["RS256"], audience=AUD, issuer=ISSUER,
                                        options={"require": ["exp", "oid", "aud", "iss"]})
                except (jwt.InvalidTokenError, AttributeError, KeyError):
                    return self.send(401, {"error": "invalid_token"})
                if claims["oid"] != oids[caller] or resource.path != APP + "/responses":
                    return self.send(403, {"error": "forbidden"})
                if parse_qs(resource.query) != {"api-version": ["2025-11-15-preview"]}:
                    return self.send(400, {"error": "bad_version"})
                body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
                seen.append(body)
                self.send(200, {"output": [{"type": "message", "content": [
                    {"type": "output_text", "text": "The release is green."}]}]})

        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, HOST)])
            today = datetime.now(timezone.utc)
            cert = (x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(key.public_key())
                    .serial_number(x509.random_serial_number()).not_valid_before(today - timedelta(minutes=1))
                    .not_valid_after(today + timedelta(days=1)).add_extension(x509.SubjectAlternativeName([x509.DNSName(HOST)]), False)
                    .add_extension(x509.BasicConstraints(ca=True, path_length=None), True).sign(key, hashes.SHA256()))
            crt, pem = root / "server.crt", root / "key.pem"
            crt.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
            pem.write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))
            msi = ThreadingHTTPServer(("127.0.0.1", 0), API)
            api = ThreadingHTTPServer(("127.0.0.1", 0), API)
            context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            context.load_cert_chain(crt, pem)
            api.socket = context.wrap_socket(api.socket, server_side=True)
            for server in (msi, api):
                Thread(target=server.serve_forever, daemon=True).start()
                self.addCleanup(server.server_close)
                self.addCleanup(server.shutdown)

            def agent(client, app=APP):
                session = requests.Session()
                session.verify = str(crt)
                session.trust_env = False
                credential = ManagedIdentityCredential(client_id=client)
                self.addCleanup(credential.close)
                return PublishedAgent(f"https://{HOST}:{api.server_port}" + app, credential, session)

            original_dns = socket.getaddrinfo
            def resolve(host, *args, **kwargs):
                return original_dns("127.0.0.1" if host == HOST else host, *args, **kwargs)

            env = {"IDENTITY_ENDPOINT": f"http://127.0.0.1:{msi.server_port}/MSI/token",
                   "IDENTITY_HEADER": header, "NO_PROXY": "localhost,127.0.0.1"}
            user = {"X-MS-CLIENT-PRINCIPAL-ID": str(uuid4())}
            with patch.dict(os.environ, env), patch("socket.getaddrinfo", side_effect=resolve):
                signed_in = create_app(agent(caller)).test_client()
                self.assertEqual(signed_in.get("/").status_code, 401)
                self.assertEqual(signed_in.get("/", headers=user).status_code, 200)
                self.assertEqual(signed_in.post("/api/chat", json={"question": "Status?"}).status_code, 401)
                allowed = signed_in.post("/api/chat", headers=user, json={"question": "Status?", "application": "another"})
                self.assertEqual((allowed.status_code, allowed.get_json()), (200, {"answer": "The release is green."}))
                denied = create_app(agent(stranger)).test_client().post("/api/chat", headers=user, json={"question": "Status?"})
                self.assertEqual(denied.status_code, 403)
                sibling = agent(caller, APP.replace("/chat/", "/other/"))
                self.assertEqual(sibling.answer("Status?")[1], 403)
                invalid = requests.Session()
                invalid.verify = str(crt)
                invalid.trust_env = False
                token = jwt.encode({"oid": oids[caller], "aud": "wrong", "iss": ISSUER, "exp": time.time() + 60},
                                   key, algorithm="RS256")
                result = invalid.post(f"https://{HOST}:{api.server_port}" + APP + "/responses",
                                      headers={"Authorization": "Bearer " + token}, json={"input": "Status?"})
                self.assertEqual(result.status_code, 401)
                self.assertEqual(seen, [{"input": "Status?"}])


if __name__ == "__main__":
    unittest.main()
