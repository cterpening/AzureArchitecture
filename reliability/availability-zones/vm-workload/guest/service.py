"""Serve the two VM tiers. Each API instance keeps its own operational journal on its data disk."""

import argparse
import base64
from contextlib import closing
import http.client
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import socket
import sqlite3
import ssl
import tempfile
from urllib.parse import urlparse


def materialize_certificate(config, directory):
    from azure.identity import ManagedIdentityCredential
    from azure.keyvault.secrets import SecretClient
    from cryptography.hazmat.primitives import serialization
    from cryptography.hazmat.primitives.serialization.pkcs12 import (
        load_key_and_certificates,
    )

    location = urlparse(config["secret_uri"])
    if location.scheme != "https" or len(location.path.split("/")) != 3:
        raise ValueError("Expected a versionless Key Vault secret URI")
    with ManagedIdentityCredential(client_id=config["client_id"]) as credential:
        with SecretClient(
            vault_url="https://" + location.netloc, credential=credential
        ) as vault:
            secret = vault.get_secret(location.path.split("/")[-1])
    key, leaf, chain = load_key_and_certificates(
        base64.b64decode(secret.value, validate=True), None
    )
    if not key or not leaf:
        raise ValueError("The selected Key Vault secret needs an exportable PFX")
    cert_path, key_path = directory / "cert.pem", directory / "key.pem"
    cert_path.write_bytes(
        b"".join(
            c.public_bytes(serialization.Encoding.PEM) for c in [leaf, *(chain or [])]
        )
    )
    key_path.write_bytes(
        key.private_bytes(
            serialization.Encoding.PEM,
            serialization.PrivateFormat.PKCS8,
            serialization.NoEncryption(),
        )
    )
    return cert_path, key_path


def fetch_status(config, trust):
    with socket.create_connection(
        (config["upstream_ip"], config.get("upstream_port", 8443)), timeout=5
    ) as raw:
        with trust.wrap_socket(raw, server_hostname=config["upstream_host"]) as secure:
            secure.sendall(
                (
                    "GET /status HTTP/1.1\r\nHost: "
                    + config["upstream_host"]
                    + "\r\nConnection: close\r\n\r\n"
                ).encode("ascii")
            )
            with http.client.HTTPResponse(secure) as response:
                response.begin()
                if response.status != 200:
                    raise OSError("Upstream unavailable")
                return json.loads(response.read(4096))


def serve(config, cert, key, journal, bind, port):
    tier = config["tier"]
    if tier not in ("front", "api"):
        raise ValueError("Unrecognized workload tier")
    trust = ssl.create_default_context(
        cadata=ssl.DER_cert_to_PEM_cert(
            base64.b64decode(config["trusted_root"], validate=True)
        )
    )
    if tier == "api":
        with closing(sqlite3.connect(journal)) as db, db:
            db.execute(
                "CREATE TABLE IF NOT EXISTS access (id INTEGER PRIMARY KEY, received TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)"
            )

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path == "/health":
                return self.reply(200, {"healthy": True})
            if self.path != "/status":
                return self.reply(404, {"error": "Unknown path"})
            if tier == "front":
                try:
                    answer = fetch_status(config, trust)
                except (OSError, ValueError, http.client.HTTPException):
                    return self.reply(502, {"error": "API unavailable"})
                return self.reply(200, {"front": socket.gethostname(), "api": answer})
            with closing(sqlite3.connect(journal, timeout=5)) as db, db:
                entry = db.execute("INSERT INTO access DEFAULT VALUES").lastrowid
            self.reply(200, {"instance": socket.gethostname(), "entry": entry})

        def reply(self, status, payload):
            body = json.dumps(payload, separators=(",", ":")).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    with ThreadingHTTPServer((bind, port), Handler) as server:
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.minimum_version = ssl.TLSVersion.TLSv1_2
        context.load_cert_chain(cert, key)
        server.socket = context.wrap_socket(server.socket, server_side=True)
        server.serve_forever()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--config", type=Path, default=Path("/etc/vm-tiers.json"))
    parser.add_argument("--bind", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=8443)
    parser.add_argument(
        "--journal", type=Path, default=Path("/srv/vm-tiers/access.sqlite")
    )
    parser.add_argument("--certificate", type=Path)
    parser.add_argument("--key", type=Path)
    args = parser.parse_args()
    if bool(args.certificate) != bool(args.key):
        parser.error("Supply both local certificate and key")
    config = json.loads(args.config.read_text())
    os.umask(0o077)
    with tempfile.TemporaryDirectory() as private:
        pair = (
            (args.certificate, args.key)
            if args.certificate
            else materialize_certificate(config, Path(private))
        )
        serve(config, *pair, args.journal, args.bind, args.port)


if __name__ == "__main__":
    main()
