"""Run the SAP edge packet paths with HAProxy, nftables and four isolated roles on local Docker."""

import argparse
import contextlib
import ipaddress
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
from uuid import uuid4

ROOT = Path(__file__).resolve().parent


def docker(*args, check=True):
    run = subprocess.run(["docker", *args], capture_output=True, text=True, timeout=45)
    if check and run.returncode:
        raise RuntimeError(f"{args[:4]}: {run.stderr or run.stdout}")
    return run


def certificates(work, cli):
    def openssl(*args):
        subprocess.run([cli, *args], cwd=work, check=True, capture_output=True)

    openssl(
        "req",
        "-x509",
        "-newkey",
        "rsa:2048",
        "-nodes",
        "-days",
        "2",
        "-subj",
        "/CN=SAP Edge Test CA",
        "-addext",
        "basicConstraints=critical,CA:TRUE",
        "-addext",
        "keyUsage=critical,keyCertSign,cRLSign",
        "-keyout",
        "ca.key",
        "-out",
        "ca.crt",
    )
    for name, host in (
        ("gateway", "fiori.lab"),
        ("dispatcher", "fiori.lab"),
        ("btp", "btp.lab"),
    ):
        openssl(
            "req",
            "-newkey",
            "rsa:2048",
            "-nodes",
            "-subj",
            "/CN=" + host,
            "-keyout",
            name + ".key",
            "-out",
            name + ".csr",
        )
        names = "DNS:" + host + (",DNS:other.lab" if name == "btp" else "")
        (work / "san").write_text(
            "subjectAltName="
            + names
            + "\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\nsubjectKeyIdentifier=hash\nauthorityKeyIdentifier=keyid,issuer\n"
        )
        openssl(
            "x509",
            "-req",
            "-in",
            name + ".csr",
            "-CA",
            "ca.crt",
            "-CAkey",
            "ca.key",
            "-CAcreateserial",
            "-days",
            "2",
            "-extfile",
            "san",
            "-out",
            name + ".crt",
        )
    (work / "gateway.pem").write_bytes(
        (work / "gateway.crt").read_bytes() + (work / "gateway.key").read_bytes()
    )
    (work / "gateway.pem").chmod(0o644)
    # No process needs the CA signing key after issuance.
    (work / "ca.key").unlink()


def exercise(work, stack, args):
    name = "sap-edge-" + uuid4().hex[:8]
    nets = {}
    for zone in ("outside", "production", "perimeter"):
        net = name + "-" + zone
        docker(
            "network",
            "create",
            "--opt",
            "com.docker.network.bridge.enable_ip_masquerade=false",
            net,
        )
        stack.callback(docker, "network", "rm", net, check=False)
        data = json.loads(docker("network", "inspect", net).stdout)[0]
        nets[zone] = (net, ipaddress.ip_network(data["IPAM"]["Config"][0]["Subnet"]))
    nodes = {}
    addresses = {}

    def node(role, zones, index):
        cid = name + "-" + role
        nodes[role] = cid
        addresses[role] = {}
        for zone in zones:
            addresses[role][zone] = str(nets[zone][1][index])
        zone = zones[0]
        docker(
            "run",
            "-d",
            "--name",
            cid,
            "--network",
            nets[zone][0],
            "--ip",
            addresses[role][zone],
            "--cap-add",
            "NET_ADMIN",
            "--sysctl",
            "net.ipv4.ip_forward=1",
            "--sysctl",
            "net.ipv4.conf.all.rp_filter=0",
            "--sysctl",
            "net.ipv4.conf.default.rp_filter=0",
            "--mount",
            f"type=bind,source={work},target=/lab,readonly",
            args.image,
            "sleep",
            "infinity",
        )
        stack.callback(docker, "rm", "-f", cid, check=False)
        for zone in zones[1:]:
            docker(
                "network", "connect", "--ip", addresses[role][zone], nets[zone][0], cid
            )
        docker("exec", cid, "ip", "route", "del", "default")

    node("fw", ["outside", "production", "perimeter"], 4)
    node("waf", ["outside", "production"], 5)
    for i, role in enumerate(("vendor", "outsider", "btp"), 6):
        node(role, ["outside"], i)
    for i, role in enumerate(("d1", "d2", "app"), 6):
        node(role, ["production"], i)
    for i, role in enumerate(("router", "connector"), 6):
        node(role, ["perimeter"], i)

    def exe(role, *cmd, check=True):
        return docker("exec", nodes[role], *cmd, check=check)

    def address(role, zone=None):
        return addresses[role][zone] if zone else next(iter(addresses[role].values()))

    def route(role, action, dest, zone):
        exe(role, "ip", "route", action, dest, "via", address("fw", zone))

    def daemon(role, port, *extra):
        docker(
            "exec",
            "-d",
            nodes[role],
            "python3",
            "/lab/endpoint.py",
            "serve",
            str(port),
            *extra,
        )

    def fetch(role, ip, port, *extra, check=True):
        return exe(
            role,
            "python3",
            "/lab/endpoint.py",
            "fetch",
            ip,
            str(port),
            *extra,
            check=check,
        )

    def expect(role, ip, port, expected, *extra):
        last = ""
        for _ in range(10):
            run = fetch(role, ip, port, *extra, check=False)
            last = run.stdout + run.stderr
            if run.returncode == 0 and expected in run.stdout:
                return
            time.sleep(0.3)
        raise RuntimeError(
            f"Expected {role} to receive {expected!r} from {ip}:{port}: {last}"
        )

    for client in ("router", "connector"):
        for target in ("btp", "app", "vendor"):
            route(client, "replace", address(target) + "/32", "perimeter")
    route("app", "replace", str(nets["perimeter"][1]), "production")
    route("vendor", "replace", str(nets["perimeter"][1]), "outside")
    policy = f"""
table inet sap {{
 chain filter {{ type filter hook forward priority filter; policy drop;
   ct state established,related accept
   ip saddr {address("vendor")} ip daddr {address("router")} tcp dport 3299 accept
   ip saddr {address("router")} ip daddr {address("vendor")} tcp dport 3299 accept
   ip saddr {address("router")} ip daddr {address("app")} tcp dport 3200 accept
   ip saddr {address("connector")} ip daddr {address("app")} tcp dport 44300 accept
 }}
 chain ingress {{ type nat hook prerouting priority dstnat; policy accept;
   ip saddr {address("vendor")} ip daddr {address("fw", "outside")} tcp dport 3299 dnat ip to {address("router")}:3299
   ip saddr {address("connector")} ip daddr {address("btp")} tcp dport 443 redirect to :8443
 }}
 chain returned {{ type nat hook postrouting priority srcnat; policy accept;
   ct status dnat ip daddr {address("router")} tcp dport 3299 snat ip to {address("fw", "perimeter")}
   ip saddr {address("router")} ip daddr {address("vendor")} tcp dport 3299 snat ip to {address("fw", "outside")}
 }}
}}
"""
    (work / "fw.nft").write_text(policy, encoding="utf-8", newline="\n")
    exe("fw", "nft", "-f", "/lab/fw.nft")
    header = "global\n  log stdout format raw local0\ndefaults\n  timeout connect 2s\n  timeout client 5s\n  timeout server 5s\n"
    (work / "gateway.cfg").write_text(
        header
        + f"""
frontend fiori
  bind {address("waf", "outside")}:443 ssl crt /lab/gateway.pem
  mode http
  http-request deny unless {{ hdr(host) -i fiori.lab }}
  http-request deny if {{ path_beg -i /sap/wdisp/admin }}
  default_backend dispatchers
backend dispatchers
  mode http
  balance roundrobin
  option httpchk GET /sap/public/ping
  http-check expect status 200
  server d1 {address("d1")}:443 ssl verify required ca-file /lab/ca.crt verifyhost fiori.lab sni str(fiori.lab) check inter 400ms fall 1 rise 1
  server d2 {address("d2")}:443 ssl verify required ca-file /lab/ca.crt verifyhost fiori.lab sni str(fiori.lab) check inter 400ms fall 1 rise 1
""",
        encoding="utf-8",
        newline="\n",
    )
    (work / "btp.cfg").write_text(
        header
        + f"""
frontend connector
  mode tcp
  bind {address("fw", "perimeter")}:8443
  tcp-request inspect-delay 2s
  tcp-request content accept if {{ req.ssl_hello_type 1 }} {{ req.ssl_sni -i btp.lab }}
  tcp-request content reject if {{ req.ssl_hello_type 1 }}
  tcp-request content reject if WAIT_END
  default_backend tunnel
backend tunnel
  mode tcp
  server btp {address("btp")}:443
""",
        encoding="utf-8",
        newline="\n",
    )
    for name_, role, cfg in (
        ("gateway", "waf", "gateway.cfg"),
        ("egress", "fw", "btp.cfg"),
    ):
        proxy = name + "-" + name_
        docker(
            "run",
            "-d",
            "--name",
            proxy,
            "--network",
            "container:" + nodes[role],
            "--mount",
            f"type=bind,source={work},target=/lab,readonly",
            args.haproxy,
            "haproxy",
            "-f",
            "/lab/" + cfg,
        )
        stack.callback(docker, "rm", "-f", proxy, check=False)
    for role in ("d1", "d2"):
        daemon(role, 443, "--tls", "dispatcher", "--label", role)
    daemon("router", 3299)
    daemon("vendor", 3299)
    daemon("app", 3200)
    daemon("app", 44300, "--tls", "dispatcher", "--label", "SAP internal")
    daemon("btp", 443, "--tls", "btp", "--label", "regional BTP")
    client = address("waf", "outside")
    expect("outsider", client, 443, "200", "--sni", "fiori.lab")
    responses = {
        fetch("outsider", client, 443, "--sni", "fiori.lab").stdout.strip()
        for _ in range(6)
    }
    assert responses == {"200 d1", "200 d2"}, responses
    expect(
        "outsider",
        client,
        443,
        "403",
        "--sni",
        "fiori.lab",
        "--path",
        "/SAP/WDISP/admin/",
    )
    docker("stop", "-t", "1", nodes["d1"])
    expect("outsider", client, 443, "200 d2", "--sni", "fiori.lab")
    expect("vendor", address("fw", "outside"), 3299, "echo")
    assert fetch("outsider", address("fw", "outside"), 3299, check=False).returncode
    expect("router", address("vendor"), 3299, "echo")
    expect("router", address("app"), 3200, "echo")
    expect("connector", address("app"), 44300, "200 SAP internal", "--sni", "fiori.lab")
    assert fetch("connector", address("app"), 3200, check=False).returncode
    expect("connector", address("btp"), 443, "200 regional BTP", "--sni", "btp.lab")
    expect("outsider", address("btp"), 443, "200 regional BTP", "--sni", "other.lab")
    assert fetch(
        "connector", address("btp"), 443, "--sni", "other.lab", check=False
    ).returncode
    assert fetch(
        "router", address("btp"), 443, "--sni", "btp.lab", check=False
    ).returncode
    route("app", "del", str(nets["perimeter"][1]), "production")
    assert fetch(
        "connector", address("app"), 44300, "--sni", "fiori.lab", check=False
    ).returncode
    route("app", "replace", str(nets["perimeter"][1]), "production")
    expect("connector", address("app"), 44300, "200 SAP internal", "--sni", "fiori.lab")
    print(
        "Verified two TLS hops, both dispatchers and failover, denied admin URI, authorized/denied support TCP, restricted BTP TLS, distinct private ports and loss/recovery of the return route."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--image", default="sap-edge-net:local")
    parser.add_argument("--haproxy", default="mirror.gcr.io/library/haproxy:3.2-alpine")
    parser.add_argument("--openssl", default="openssl")
    parser.add_argument("--built", action="store_true")
    args = parser.parse_args()
    if not args.built:
        subprocess.run(["docker", "build", "-t", args.image, str(ROOT)], check=True)
    with tempfile.TemporaryDirectory() as folder, contextlib.ExitStack() as stack:
        work = Path(folder)
        shutil.copyfile(ROOT / "endpoint.py", work / "endpoint.py")
        certificates(work, args.openssl)
        exercise(work, stack, args)
