"""Two independently secured SQL Server Developer instances with proper TLS for the drill."""
from contextlib import ExitStack
from datetime import datetime, timedelta, timezone
from ipaddress import ip_address
import os
from pathlib import Path
import secrets
import subprocess
import time
from uuid import uuid4

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import ExtendedKeyUsageOID, NameOID
import pytds

IMAGE = os.environ.get("SILK_TEST_SQL_IMAGE", "mcr.microsoft.com/mssql/server:2022-latest")


def certificates(directory):
    def name(cn):
        return x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, cn)])
    ca_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    leaf_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    now = datetime.now(timezone.utc)
    def cert(subject, issuer, public):
        return (x509.CertificateBuilder().subject_name(name(subject)).issuer_name(name(issuer)).public_key(public)
                .serial_number(x509.random_serial_number()).not_valid_before(now - timedelta(days=1))
                .not_valid_after(now + timedelta(days=2)))
    ca = (cert("Pilot CA", "Pilot CA", ca_key.public_key()).add_extension(x509.BasicConstraints(ca=True, path_length=0), True)
          .add_extension(x509.SubjectKeyIdentifier.from_public_key(ca_key.public_key()), False)
          .add_extension(x509.KeyUsage(False, False, False, False, False, True, True, False, False), True).sign(ca_key, hashes.SHA256()))
    server = (cert("localhost", "Pilot CA", leaf_key.public_key())
              .add_extension(x509.SubjectAlternativeName([x509.DNSName("localhost"), x509.DNSName("clone.silk.svc.cluster.local"),
                                                         x509.IPAddress(ip_address("127.0.0.1"))]), False)
              .add_extension(x509.AuthorityKeyIdentifier.from_issuer_public_key(ca_key.public_key()), False)
              .add_extension(x509.BasicConstraints(ca=False, path_length=None), True)
              .add_extension(x509.KeyUsage(True, False, True, False, False, False, False, False, False), True)
              .add_extension(x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH]), False).sign(ca_key, hashes.SHA256()))
    for fname, obj in (("ca.pem", ca), ("server.pem", server)):
        Path(directory, fname).write_bytes(obj.public_bytes(serialization.Encoding.PEM))
    Path(directory, "server.key").write_bytes(leaf_key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.TraditionalOpenSSL,
                                                                     serialization.NoEncryption()))


class Lab:
    def __init__(self, files, stack):
        self.files = files
        self.ca = str(files / "ca.pem")
        self.sa = "Aa1!" + secrets.token_urlsafe(24)
        self.reader = "Aa1!" + secrets.token_urlsafe(24)
        self.nodes = []
        self.ports = []
        prefix = "silk-drill-" + uuid4().hex[:8]
        (files / "mssql.conf").write_text("[network]\ntlscert=/var/opt/mssql/secrets/server.pem\ntlskey=/var/opt/mssql/secrets/server.key\n"
                                         "tlsprotocols=1.2\nforceencryption=1\n")
        for i in range(2):
            name = prefix + ("-src" if i == 0 else "-clone")
            self.nodes.append(name)
            stack.callback(lambda n=name: subprocess.run(["docker", "rm", "-f", "-v", n], capture_output=True))
            bootstrap = ("install -d -o 10001 -g 0 /var/opt/mssql/secrets; "
                         "install -o 10001 -g 0 -m 600 /tmp/leaf.key /var/opt/mssql/secrets/server.key; "
                         "install -o 10001 -g 0 -m 644 /tmp/leaf.pem /var/opt/mssql/secrets/server.pem; "
                         "exec runuser -u mssql -- /opt/mssql/bin/launch_sqlservr.sh /opt/mssql/bin/sqlservr")
            self.docker("create", "--name", name, "--hostname", name, "--user", "root", "--entrypoint", "/bin/bash",
                        "-p", "127.0.0.1::1433", "-e", "ACCEPT_EULA=Y", "-e", "MSSQL_PID=Developer",
                        "-e", "MSSQL_SA_PASSWORD", "-e", "MSSQL_MEMORY_LIMIT_MB=2304", IMAGE, "-ec", bootstrap)
            for f, target in (("server.key", "/tmp/leaf.key"), ("server.pem", "/tmp/leaf.pem"), ("mssql.conf", "/var/opt/mssql/mssql.conf")):
                self.docker("cp", str(files / f), name + ":" + target)
            self.docker("start", name)
            self.ports.append(int(self.docker("port", name, "1433/tcp").rsplit(":", 1)[1]))
        for i, name in enumerate(self.nodes):
            end = time.monotonic() + 140
            while True:
                try:
                    self.execute(i, "master", "SELECT 1")
                    break
                except (pytds.Error, OSError, ConnectionError) as err:
                    if time.monotonic() >= end:
                        raise RuntimeError(name + " SQL TLS readiness failed") from err
                    time.sleep(1)

    def docker(self, *args):
        result = subprocess.run(["docker", *args], env=dict(os.environ, MSSQL_SA_PASSWORD=self.sa),
                                capture_output=True, encoding="utf-8", errors="replace", timeout=240)
        if result.returncode:
            raise RuntimeError(result.stderr.strip())
        return result.stdout.strip()

    def connect(self, i, db="master", user="sa"):
        return pytds.connect(server="localhost", port=self.ports[i], database=db, user=user,
                             password=self.sa if user == "sa" else self.reader, cafile=self.ca, validate_host=True,
                             login_timeout=5, timeout=30, autocommit=True, disable_connect_retry=True)

    def execute(self, i, db, statement, params=()):
        with self.connect(i, db) as c, c.cursor() as q:
            q.execute(statement, params)
            while q.nextset():
                pass

    def seed(self):
        self.execute(0, "master", "CREATE DATABASE Inventory")
        self.execute(0, "Inventory", """CREATE TABLE dbo.Inventory (sku varchar(40) PRIMARY KEY, quantity int NOT NULL,
                                      watermark bigint NOT NULL, committed_utc datetime2 NOT NULL);
                                      INSERT dbo.Inventory VALUES ('A100',8,1,SYSUTCDATETIME()),('B200',120,1,SYSUTCDATETIME())""")

    def clone(self):
        self.execute(0, "master", "BACKUP DATABASE Inventory TO DISK='/var/opt/mssql/data/pilot.bak' WITH COPY_ONLY,CHECKSUM")
        self.docker("cp", self.nodes[0] + ":/var/opt/mssql/data/pilot.bak", str(self.files / "copy.bak"))
        self.docker("cp", str(self.files / "copy.bak"), self.nodes[1] + ":/tmp/copy.bak")
        self.execute(1, "master", "RESTORE DATABASE pilot_inventory_v1 FROM DISK='/tmp/copy.bak' WITH RECOVERY,CHECKSUM")
        self.execute(1, "master", "CREATE LOGIN pilot_reader WITH PASSWORD=N'" + self.reader + "'")
        self.execute(1, "pilot_inventory_v1", "CREATE USER pilot_reader FOR LOGIN pilot_reader; GRANT SELECT ON dbo.Inventory TO pilot_reader")
