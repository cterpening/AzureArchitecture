"""Apply a regional edge's declared overlay and BGP policies during guest startup."""

import json
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

from azure.identity import ManagedIdentityCredential
from routing import configuration, render
from tunnel import apply, retrieve


def main():
    config = json.loads(Path("/etc/azure-edge.json").read_text())
    edge = config["edge"]
    routing = render(configuration(edge, config["router_id"], config["azure_peers"]))
    with ManagedIdentityCredential(client_id=config["client_id"]) as credential:
        for tunnel in edge["tunnels"]:
            apply(tunnel, retrieve(tunnel["secret_uri"], credential))
    with tempfile.NamedTemporaryFile(dir="/etc/frr", mode="w", delete=False) as new:
        target = Path(new.name)
        try:
            new.write(routing)
            new.flush()
            os.fsync(new.fileno())
            shutil.chown(target, user="frr", group="frr")
            target.chmod(0o640)
            target.replace("/etc/frr/frr.conf")
        finally:
            target.unlink(missing_ok=True)
    subprocess.run(["sysctl", "-w", "net.ipv4.ip_forward=1"], check=True)
    subprocess.run(["systemctl", "reload-or-restart", "frr"], check=True)


if __name__ == "__main__":
    main()
