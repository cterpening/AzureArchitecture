"""Exercise the shipped guest through independent TLS hops, isolated networks and a durable data volume."""

import base64
from contextlib import ExitStack
from datetime import UTC, datetime, timedelta
import json
from pathlib import Path
import subprocess
import tempfile
import time
import uuid

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import NameOID

ROOT = Path(__file__).resolve().parents[1]
PYTHON = "mirror.gcr.io/library/python@sha256:b47659d21a60135f52f162f9a9234784dcef99bdbaf6cd57c8486bfd0eddb29d"
HAPROXY = "mirror.gcr.io/library/haproxy@sha256:eafff59d618230cbbfac285637a1d4e8320b44f36d5fafde41926e86b2bb126e"
NGINX = "nginxinc/nginx-unprivileged@sha256:0c79d56aee561a1d81c63f00eee5fb5fe29279560cdc55e91425133104c7fbe6"


def issue(folder):
    now = datetime.now(UTC)

    def key():
        return rsa.generate_private_key(public_exponent=65537, key_size=2048)

    def name(host):
        return x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, host)])

    def builder(subject, issuer, k):
        return (
            x509.CertificateBuilder()
            .subject_name(subject)
            .issuer_name(issuer)
            .public_key(k.public_key())
            .serial_number(x509.random_serial_number())
            .not_valid_before(now - timedelta(minutes=1))
            .not_valid_after(now + timedelta(days=1))
        )

    ca = key()
    authority = (
        builder(name("vm-tier-test"), name("vm-tier-test"), ca)
        .add_extension(
            x509.SubjectKeyIdentifier.from_public_key(ca.public_key()), critical=False
        )
        .add_extension(
            x509.KeyUsage(False, False, False, False, False, True, True, False, False),
            critical=True,
        )
        .add_extension(x509.BasicConstraints(ca=True, path_length=0), critical=True)
        .sign(ca, hashes.SHA256())
    )
    (folder / "ca.pem").write_bytes(authority.public_bytes(serialization.Encoding.PEM))
    for host in ("gateway", "front", "api"):
        private = key()
        cert = (
            builder(name(host), authority.subject, private)
            .add_extension(
                x509.AuthorityKeyIdentifier.from_issuer_public_key(ca.public_key()),
                critical=False,
            )
            .add_extension(
                x509.BasicConstraints(ca=False, path_length=None), critical=True
            )
            .add_extension(
                x509.ExtendedKeyUsage([x509.oid.ExtendedKeyUsageOID.SERVER_AUTH]),
                critical=False,
            )
            .add_extension(
                x509.SubjectAlternativeName([x509.DNSName(host)]), critical=False
            )
            .sign(ca, hashes.SHA256())
        )
        (folder / (host + ".crt")).write_bytes(
            cert.public_bytes(serialization.Encoding.PEM)
        )
        path = folder / (host + ".key")
        path.write_bytes(
            private.private_bytes(
                serialization.Encoding.PEM,
                serialization.PrivateFormat.PKCS8,
                serialization.NoEncryption(),
            )
        )
        path.chmod(0o644)  # disposable test key for the unprivileged NGINX service
    return base64.b64encode(authority.public_bytes(serialization.Encoding.DER)).decode()


def exercise(folder):
    trust = issue(folder)
    for tier in ("front", "api"):
        (folder / (tier + ".json")).write_text(
            json.dumps(
                {
                    "tier": tier,
                    "trusted_root": trust,
                    "upstream_ip": "api-lb",
                    "upstream_host": "api",
                }
            )
        )
    (folder / "gateway.conf").write_text("""pid /tmp/nginx.pid;
events {}
http { server { listen 8443 ssl; ssl_certificate /test/gateway.crt; ssl_certificate_key /test/gateway.key;
  location / { proxy_ssl_verify on; proxy_ssl_server_name on; proxy_ssl_name front;
      proxy_ssl_trusted_certificate /test/ca.pem; proxy_pass https://front:8443; }
} }
""")
    # This listener forwards the TLS stream unchanged, matching the port mapping on the Azure internal load balancer.
    (folder / "lb.conf").write_text("""global
  maxconn 32
defaults
  mode tcp
  timeout connect 3s
  timeout client 10s
  timeout server 10s
listen api-tls
  bind :8443
  server api api:8443
""")
    tag = "vm-tier-" + uuid.uuid4().hex[:9]

    def docker(*args, check=True):
        return subprocess.run(
            ["docker", *args], capture_output=True, text=True, check=check
        )

    with ExitStack() as stack:
        names = {
            s: tag + "-" + s for s in ("clients", "frontend", "upstream", "backend")
        }
        for network in names.values():
            docker("network", "create", "--internal", network)
            stack.callback(docker, "network", "rm", network, check=False)
        vol = tag + "-journal"
        docker("volume", "create", vol)
        stack.callback(docker, "volume", "rm", vol, check=False)

        def start(alias, net, img, args, extra=()):
            n = tag + "-" + alias
            command = [
                "run",
                "-d",
                "--name",
                n,
                "--network",
                names[net],
                "--network-alias",
                alias,
                "--cap-drop=ALL",
                "--mount",
                f"type=bind,source={folder},target=/test,readonly",
                *extra,
                img,
                *args,
            ]
            docker(*command)
            stack.callback(docker, "rm", "-f", n, check=False)
            return n

        guest_mount = (
            "--mount",
            f"type=bind,source={ROOT/'guest/service.py'},target=/app.py,readonly",
        )

        def guest(tier, net):
            opt = list(guest_mount)
            if tier == "api":
                opt.extend(("--mount", "type=volume,source=" + vol + ",target=/data"))
            return start(
                tier,
                net,
                PYTHON,
                [
                    "python",
                    "/app.py",
                    "--config",
                    "/test/" + tier + ".json",
                    "--certificate",
                    "/test/" + tier + ".crt",
                    "--key",
                    "/test/" + tier + ".key",
                    "--journal",
                    "/data/access.sqlite",
                ],
                opt,
            )

        api = guest("api", "backend")
        lb = start(
            "api-lb",
            "backend",
            HAPROXY,
            ["haproxy", "-W", "-db", "-f", "/test/lb.conf"],
        )
        docker("network", "connect", "--alias", "api-lb", names["upstream"], lb)
        front = guest("front", "upstream")
        docker("network", "connect", "--alias", "front", names["frontend"], front)
        gateway = start(
            "gateway",
            "frontend",
            NGINX,
            ["nginx", "-c", "/test/gateway.conf", "-g", "daemon off;"],
        )
        docker("network", "connect", "--alias", "gateway", names["clients"], gateway)
        client = start(
            "client", "clients", PYTHON, ["python", "-c", "import time;time.sleep(300)"]
        )
        get = """import ssl,urllib.request; ctx=ssl.create_default_context(cafile='/test/ca.pem'); print(urllib.request.urlopen('https://gateway:8443/status',context=ctx,timeout=4).read().decode())"""

        def status():
            last = ""
            for _ in range(30):
                result = docker("exec", client, "python", "-c", get, check=False)
                if result.returncode == 0:
                    return json.loads(result.stdout)
                last = result.stderr
                time.sleep(0.3)
            raise ValueError(last + docker("logs", lb, check=False).stderr[-1500:])

        assert status()["api"]["entry"] == 1
        for target, net in ((api, "backend"), (front, "frontend")):
            data = json.loads(docker("inspect", target).stdout)[0]
            ip = data["NetworkSettings"]["Networks"][names[net]]["IPAddress"]
            denied = docker(
                "exec",
                client,
                "python",
                "-c",
                "import socket,sys; socket.create_connection((sys.argv[1],8443),timeout=2).close()",
                ip,
                check=False,
            )
            assert denied.returncode != 0 and (
                "timed out" in denied.stderr
                or "unreachable" in denied.stderr
                or "refused" in denied.stderr
            ), denied
        docker("restart", api)
        assert status()["api"]["entry"] == 2
    print(
        "Verified three TLS boundaries, blocked direct client traffic to both VM tiers and retained the backend journal after restart."
    )


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        exercise(Path(tmp))
