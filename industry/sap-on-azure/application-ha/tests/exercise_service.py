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
from verify_bw import annual_volume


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
        "subjectAltName=DNS:localhost,DNS:bw-db",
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
    (work / "seed.sql").write_text(
        "CREATE TABLE sales (transaction_id text PRIMARY KEY, fiscal_year text NOT NULL);\n"
        "INSERT INTO sales VALUES ('a','2024'),('b','2025'),('c','2025'),('d','2025');\n"
        "CREATE USER report_reader PASSWORD 'local-fixture-only';\n"
        "GRANT SELECT ON sales TO report_reader;\n",
        encoding="utf-8",
    )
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
        db_network = prefix + "-db"
        docker("network", "create", "--internal", db_network)
        stack.callback(cleanup, "network", "rm", db_network)

        def start(name, *parts, network=prefix):
            docker(
                "run",
                "-d",
                "--network",
                network,
                "--name",
                prefix + name,
                "-v",
                project + ":/work:ro",
                *parts,
            )
            stack.callback(cleanup, "rm", "-f", prefix + name)

        start(
            "db",
            "--network-alias",
            "bw-db",
            "-e",
            "POSTGRES_PASSWORD=local-admin-fixture",
            "-v",
            str(work / "seed.sql") + ":/docker-entrypoint-initdb.d/seed.sql:ro",
            "--entrypoint",
            "sh",
            args.database_image,
            "-ec",
            "install -m 600 -o postgres -g postgres /work/key.pem /tmp/bw-key.pem && "
            "exec docker-entrypoint.sh postgres -c ssl=on -c ssl_cert_file=/work/cert.pem -c ssl_key_file=/tmp/bw-key.pem",
            network=db_network,
        )
        for _ in range(90):
            ready = subprocess.run(
                [
                    "docker",
                    "exec",
                    prefix + "db",
                    "psql",
                    "-U",
                    "postgres",
                    "-Atc",
                    "SELECT count(*) FROM sales",
                ],
                capture_output=True,
                text=True,
            )
            if ready.returncode == 0 and ready.stdout.strip() == "4":
                break
            time.sleep(0.5)
        else:
            raise RuntimeError(
                "PostgreSQL did not finish loading the synthetic BW facts."
            )
        gateway_image = args.gateway_image
        if not gateway_image:
            gateway_image = prefix + "-gateway:local"
            docker(
                "build",
                "--build-arg",
                "PYTHON_BASE=" + args.python_image,
                "-t",
                gateway_image,
                str(ROOT / "tests"),
            )
            stack.callback(cleanup, "image", "rm", gateway_image)
        for node in ("a", "b"):
            start(
                node,
                "--network-alias",
                "peer-" + node,
                "-e",
                "NODE=" + node,
                gateway_image,
                "python",
                "/work/server.py",
            )
            docker("network", "connect", db_network, prefix + node)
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

        def diagnostic_logs(exception_type, exception, traceback):
            if exception_type:
                for node in ("a", "b", "db", "lb"):
                    subprocess.run(
                        ["docker", "logs", "--tail", "20", prefix + node], check=False
                    )

        stack.push(diagnostic_logs)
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
        privileges = docker(
            "exec",
            prefix + "db",
            "psql",
            "-U",
            "postgres",
            "-Atc",
            "SELECT has_table_privilege('report_reader', 'sales', 'SELECT'), "
            "has_table_privilege('report_reader', 'sales', 'INSERT,UPDATE,DELETE')",
        )
        assert privileges == "t|f", privileges

        def bw(year, expected, credential=token):
            annual_volume(
                origin,
                cert,
                credential,
                "ZBW_TRANSACTIONS_SRV",
                "AnnualVolumeSet",
                "FiscalYear",
                "TransactionCount",
                year,
                expected,
            )

        bw("2024", 1)
        bw("2025", 3)
        for year, expected, credential, reason in [
            ("2025", 4, token, "differs"),
            ("2023", 0, token, "single aggregate"),
            ("2025", 3, "denied", "401"),
        ]:
            try:
                bw(year, expected, credential)
            except ValueError as exc:
                assert reason in str(exc), exc
            else:
                raise AssertionError("Unreconciled or unauthorized BW query passed.")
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
        bw("2025", 3)
        docker("stop", "-t", "2", prefix + "db")
        try:
            bw("2025", 3)
        except ValueError as exc:
            assert "503" in str(exc), exc
        else:
            raise AssertionError(
                "The query answered with stale data after stopping the database."
            )
        print(
            "BW/4HANA reporting verified a read-only SQL role, distinct annual counts, missing-year, mismatch and access denials, a reconciled read after peer loss and HTTP 503 after database loss."
        )
        business_partner(origin, cert, token, "100001")
        print(
            "S/4HANA read contract, TLS CA denial, unauthorized and missing-key responses, two healthy peers and a successful read after losing the first peer verified."
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--openssl", default="openssl")
    parser.add_argument("--python-image", default="python:3.13-slim")
    parser.add_argument("--gateway-image", help="Prebuilt image from tests/Dockerfile.")
    parser.add_argument("--database-image", default="postgres:17-alpine")
    parser.add_argument(
        "--haproxy-image", default="mirror.gcr.io/library/haproxy:3.2-alpine"
    )
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as directory:
        run(args, Path(directory))
