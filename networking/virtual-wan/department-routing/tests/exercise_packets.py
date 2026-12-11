"""Exercise the projected paths with real Linux forwarding and the shipped inline policy."""
from contextlib import ExitStack
import json
from pathlib import Path
from statistics import median
import subprocess
import time
import uuid

import yaml

ROOT = Path(__file__).resolve().parents[1]


def exercise(work, hosts, paths, image):
    def docker(*args, input_text=None, check=True):
        result = subprocess.run(["docker", *args], input=input_text, capture_output=True, text=True)
        if check and result.returncode:
            raise RuntimeError(f"docker {args}: {result.stdout} {result.stderr}")
        return result

    label = "dept-test-" + uuid.uuid4().hex[:8]
    components = yaml.safe_load((ROOT / "appliance.cloud-config").read_text(encoding="utf-8"))
    for f in components["write_files"]:
        (work / Path(f["path"]).name).write_bytes(f["content"].encode("utf-8"))
    server = """from http.server import BaseHTTPRequestHandler, HTTPServer
import sys
class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"department response")
    def log_message(self, *args):
        pass
HTTPServer(("0.0.0.0", int(sys.argv[1])), Handler).serve_forever()
"""
    (work / "service.py").write_text(server, encoding="utf-8")
    members = sorted({node for path in paths.values() for node in path})
    edges = sorted({tuple(sorted((a, b))) for path in paths.values() for a, b in zip(path, path[1:])})
    with ExitStack() as cleanup:
        wires = {}
        for i, pair in enumerate(edges):
            wire = f"{label}-{i}"
            # Docker's internal-bridge filter rejects legitimate routed IPs outside the link prefix.
            # Use an unmasqueraded wire; each guest gets only the explicit local routes below.
            docker("network", "create", "--opt", "com.docker.network.bridge.enable_ip_masquerade=false", wire)
            cleanup.callback(docker, "network", "rm", wire)
            wires[pair] = wire
        addr = {}
        for n in members:
            connected = [w for k, w in wires.items() if n in k]
            name = label + "-" + n
            args = ["run", "--detach", "--name", name, "--network", connected[0], "--cap-add", "NET_ADMIN",
                    "--sysctl", "net.ipv4.ip_forward=1", "--mount", f"type=bind,source={work},target=/fixtures,readonly",
                    image, "sleep", "infinity"]
            docker(*args)
            cleanup.callback(docker, "rm", "-f", name)
            for segment in connected[1:]:
                docker("network", "connect", segment, name)
            networks = json.loads(docker("inspect", name).stdout)[0]["NetworkSettings"]["Networks"]
            addr[n] = {w: networks[w]["IPAddress"] for w in connected}
        plans = {n: {} for n in members}
        for (_, dst), path in paths.items():
            for current, after in zip(path, path[1:]):
                wire = wires[tuple(sorted((current, after)))]
                gateway = addr[after][wire]
                assert plans[current].setdefault(dst, gateway) == gateway
        for n in members:
            commands = ["route flush default"]
            if n in hosts:
                commands.append(f"addr add {hosts[n]}/32 dev lo")
            commands.extend(f"route add {hosts[dst]}/32 via {gateway}" for dst, gateway in plans[n].items())
            docker("exec", "-i", label + "-" + n, "ip", "-batch", "-", input_text="\n".join(commands) + "\n")
            if n in ("otTransit", "itTransit"):
                docker("exec", label + "-" + n, "nft", "add", "table", "inet", "platform_fixture")
                for _ in range(2):
                    docker("exec", label + "-" + n, "nft", "-f", "/fixtures/department.nft")
                assert "platform_fixture" in docker("exec", label + "-" + n, "nft", "list", "tables").stdout
                docker("exec", label + "-" + n, "suricata", "-T", "-c", "/etc/suricata/suricata.yaml", "-S", "/fixtures/department.rules")
                docker("exec", "-d", label + "-" + n, "suricata", "-c", "/etc/suricata/suricata.yaml",
                       "-S", "/fixtures/department.rules", "--set", "stream.inline=yes", "-q", "0")
            elif n in hosts:
                for port in ("80", "8081"):
                    docker("exec", "-d", label + "-" + n, "python3", "/fixtures/service.py", port)

        def fetch(src, dst, path="/", port=80, check=True):
            result = docker("exec", label + "-" + src, "curl", "--noproxy", "*", "--silent", "--show-error",
                            "--fail", "--interface", hosts[src], "--max-time", "1.5", "--output", "/dev/null",
                            "--write-out", "%{http_code} %{time_total}", f"http://{hosts[dst]}:{port}{path}", check=check)
            return result

        for src, dst in [("branch", "otA"), ("branch", "itA"), ("itA", "itB"), ("otA", "itA")]:
            until = time.monotonic() + 20
            while time.monotonic() < until:
                if fetch(src, dst, check=False).returncode == 0:
                    break
                time.sleep(0.2)
            else:
                for role in paths[src, dst]:
                    name = label + "-" + role
                    print(role, docker("exec", name, "ip", "route").stdout)
                    if role.endswith("Transit"):
                        print(docker("exec", name, "tail", "-n", "15", "/var/log/suricata/suricata.log", check=False).stdout)
                        print(docker("exec", name, "cat", "/proc/net/netfilter/nfnetlink_queue", check=False).stdout)
                raise AssertionError(f"Unable to establish the local {src} -> {dst} route")
            latency = [float(fetch(src, dst).stdout.split()[1]) * 1000 for _ in range(5)]
            print(f"{src} -> {dst}: {' -> '.join(paths[src, dst])}, local HTTP median {median(latency):.2f} ms")
        assert fetch("branch", "itA", "/inspection-check").returncode == 0
        assert fetch("branch", "itA", port=8081).returncode == 0
        for src, dst, nva in [("branch", "otA", "otTransit"), ("itA", "itB", "itTransit")]:
            assert fetch(src, dst, "/inspection-check", check=False).returncode == 28
            assert fetch(src, dst, port=8081, check=False).returncode == 28
            logs = docker("exec", label + "-" + nva, "cat", "/var/log/suricata/eve.json").stdout
            events = [json.loads(line) for line in logs.splitlines() if line.strip()]
            assert any(e.get("alert", {}).get("signature_id") == 1000001 and e["alert"]["action"] == "blocked" for e in events)
        print("Observed both inline IPS verdicts and L4 denials; the direct branch-to-IT path preserved both requests.")
