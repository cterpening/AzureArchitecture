"""Run two private TLS application peers behind a real HAProxy TCP load balancer."""

import argparse
from contextlib import closing, ExitStack
from http.client import HTTPSConnection
import json
from pathlib import Path
import shutil
import sqlite3
import ssl
import subprocess
import sys
import tempfile
import time
from uuid import uuid4

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from verify_service import business_partner


def command(*args, **opts):
    return subprocess.run(
        args, check=True, text=True, capture_output=True, **opts
    ).stdout.strip()


def run(args, work):
    prefix = "sap-read-" + uuid4().hex[:9]
    project = str(work.resolve())
    token = "disposable-local-token"
    cert = str(work / "cert.pem")
    command(
        args.openssl,
        "req",
        "-x509",
        "-newkey",
        "rsa:2048",
        "-nodes",
        "-days",
        "1",
        "-subj",
        "/CN=localhost",
        "-addext",
        "subjectAltName=DNS:localhost",
        "-keyout",
        str(work / "key.pem"),
        "-out",
        cert,
    )
    shutil.copyfile(ROOT / "tests" / "odata_fixture.py", work / "server.py")
    with closing(sqlite3.connect(work / "facts.db")) as db:
        db.execute("CREATE TABLE partner (id TEXT PRIMARY KEY)")
        db.execute("INSERT INTO partner VALUES ('100001')")
        db.commit()
    (work / "haproxy.cfg").write_text(
        """global
    maxconn 128
defaults
    mode tcp
    timeout connect 2s
    timeout client 10s
    timeout server 10s
frontend private_tls
    bind *:8443
    default_backend sap
backend sap
    balance roundrobin
    option httpchk
    http-check send meth GET uri /sap/public/ping
    http-check expect status 200
    default-server inter 300ms fall 1 rise 1
    server a peer-a:8443 check check-ssl verify required ca-file /work/cert.pem
    server b peer-b:8443 check check-ssl verify required ca-file /work/cert.pem
""",
        encoding="utf-8",
    )
    with ExitStack() as stack:

        def docker(*parts):
            return command("docker", *parts)

        def cleanup(*parts):
            subprocess.run(["docker", *parts], capture_output=True)

        docker("network", "create", prefix)
        stack.callback(cleanup, "network", "rm", prefix)

        def start(name, *parts):
            docker(
                "run",
                "-d",
                "--network",
                prefix,
                "--name",
                prefix + name,
                "-v",
                project + ":/work:ro",
                *parts,
            )
            stack.callback(cleanup, "rm", "-f", prefix + name)

        for node in ("a", "b"):
            start(
                node,
                "--network-alias",
                "peer-" + node,
                "-e",
                "NODE=" + node,
                args.python_image,
                "python",
                "/work/server.py",
            )
        start(
            "lb",
            "-p",
            "127.0.0.1::8443",
            args.haproxy_image,
            "haproxy",
            "-f",
            "/work/haproxy.cfg",
        )
        port = int(docker("port", prefix + "lb", "8443/tcp").rsplit(":", 1)[1])
        origin = "https://localhost:" + str(port)

        def ping():
            conn = HTTPSConnection(
                "localhost",
                port,
                context=ssl.create_default_context(cafile=cert),
                timeout=2,
            )
            try:
                conn.request("GET", "/sap/public/ping")
                return json.loads(conn.getresponse().read())["node"]
            finally:
                conn.close()

        def available(expected):
            seen = set()
            for _ in range(60):
                try:
                    seen.add(ping())
                except OSError:
                    pass
                if seen == expected:
                    return
                time.sleep(0.2)
            raise AssertionError(f"Expected healthy nodes {expected}, observed {seen}")

        available({"a", "b"})
        business_partner(origin, cert, token, "100001")
        for credential, record, status in [
            ("denied", "100001", 401),
            (token, "999999", 404),
        ]:
            try:
                business_partner(origin, cert, credential, record)
            except ValueError as exc:
                assert str(status) in str(exc), exc
            else:
                raise AssertionError("Unexpected access or missing-record result.")
        try:
            business_partner(origin, None, token, "100001")
        except ssl.SSLCertVerificationError:
            pass
        else:
            raise AssertionError("Untrusted Gateway TLS certificate accepted.")
        docker("stop", "-t", "1", prefix + "a")
        available({"b"})
        business_partner(origin, cert, token, "100001")
        print(
            "S/4HANA read contract, TLS CA denial, unauthorized and missing-key responses, two healthy peers and a successful read after losing the first peer verified."
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--openssl", default="openssl")
    parser.add_argument("--python-image", default="python:3.13-slim")
    parser.add_argument(
        "--haproxy-image", default="mirror.gcr.io/library/haproxy:3.2-alpine"
    )
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as directory:
        run(args, Path(directory))
