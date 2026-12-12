"""Exercise private NFS access and a verified recovery copy with real Ganesha servers and libnfs clients."""
import argparse
import secrets
import subprocess
import time
from pathlib import Path
from uuid import uuid4

HERE = Path(__file__).resolve().parent


def docker(*args, check=True):
    result = subprocess.run(["docker", *args], text=True, capture_output=True, timeout=180)
    if check and result.returncode:
        raise RuntimeError(f"{args[:3]}: {result.stderr or result.stdout}")
    return result


def exercise(image):
    tag = "sap-" + uuid4().hex[:10]
    networks, nodes = [], []
    def network(role):
        name = tag + "-" + role
        docker("network", "create", "--internal", name)
        networks.append(name)
        return name

    def node(role, net, *extra):
        name = tag + "-" + role
        docker("run", "-d", "--name", name, "--network", net, "--network-alias", role, image, *extra)
        nodes.append(name)
        return name

    def shell(node, cmd, check=True):
        return docker("exec", node, "sh", "-ec", cmd, check=check)

    def url(host, file=""):
        return f"nfs://{host}/sapmnt-prd/{file}?version=4"

    try:
        prod, dr, sandbox = [network(n) for n in ("production", "recovery", "sandbox")]
        source, target = node("primary", prod), node("secondary", dr)
        prod_app = node("primary-app", prod, "sleep", "infinity")
        dr_app = node("recovery-app", dr, "sleep", "infinity")
        isolated = node("sandbox-app", sandbox, "sleep", "infinity")
        copy = node("fixture-replicator", prod, "sleep", "infinity")
        docker("network", "connect", dr, copy)
        for server, client, address in ((source, prod_app, "primary"), (target, dr_app, "secondary")):
            for _ in range(30):
                if shell(client, f"timeout 3 nfs-ls '{url(address)}'", False).returncode == 0:
                    break
                time.sleep(1)
            else:
                raise RuntimeError(docker("logs", server, check=False).stderr[-3000:])
        token = secrets.token_hex(24)
        file = "recovery-proof"
        shell(prod_app, f"printf '%s' '{token}' >/tmp/payload && nfs-cp /tmp/payload '{url('primary', file)}'")
        written = shell(prod_app, f"nfs-cat '{url('primary', file)}'").stdout
        assert written == token, f"Source content differs: {written!r}"
        assert shell(dr_app, f"nfs-cat '{url('secondary', file)}'", False).returncode != 0
        server_ip = docker("inspect", "--format", "{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}", source).stdout.strip()
        assert shell(isolated, f"timeout 4 nfs-ls '{url(server_ip)}'", False).returncode != 0
        shell(copy, f"nfs-cp '{url('primary', file)}' /tmp/checkpoint && nfs-cp /tmp/checkpoint '{url('secondary', file)}'")
        docker("stop", "-t", "1", source)
        assert shell(prod_app, f"timeout 4 nfs-cat '{url(server_ip, file)}'", False).returncode != 0
        assert shell(dr_app, f"nfs-cat '{url('secondary', file)}'").stdout == token
        print("NFSv4 source write/read passed; sandbox direct-IP access denied; recovery file absent before copy, exact after source outage.")
    finally:
        for name in reversed(nodes):
            docker("rm", "-f", name, check=False)
        for name in reversed(networks):
            docker("network", "rm", name, check=False)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--image", default="local-sap-landscape-nfs")
    parser.add_argument("--built", action="store_true")
    args = parser.parse_args()
    if not args.built:
        subprocess.run(["docker", "build", "-t", args.image, str(HERE)], check=True)
    exercise(args.image)
