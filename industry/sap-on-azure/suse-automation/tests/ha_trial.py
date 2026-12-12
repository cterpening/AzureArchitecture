"""Render SUSE's actual two HANA replication functions on their respective guest hostnames."""
from copy import deepcopy
import json
from pathlib import Path
import socket
import sys
from types import SimpleNamespace
from unittest.mock import patch

sys.path.insert(0,"/pilot")
from guest import rendered_replication, run

bundle, media = Path("/bundle"), Path("/sapmedia")
host = socket.gethostname()
primary = host == "hanaqas"
config = {
    "ha_enabled":True, "monitoring_enabled": True, "hana_archive_file":"/sapmedia/HANA/approved.SAR",
    "nodes": [
        {"host":"hanaqas", "sid":"QAS", "instance":"10", "password":"synthetic-only",
         "install":{"root_user":"root"}, "exporter":{"exposition_port":9668}, "primary":{"name":"SITEA"}},
        {"host":"hanadr", "sid":"QAS", "instance":"10", "password":"synthetic-only",
         "install":{"root_user":"root"}, "exporter":{"exposition_port":9668},
         "secondary":{"name":"SITEB","remote_host":"hanaqas","remote_instance":"10","replication_mode":"sync","operation_mode":"logreplay"}}
    ]
}
secret = Path("/tmp/approved-ha.json")
def render(document):
    secret.write_text(json.dumps({"hana":document}))
    secret.chmod(0o600)
    return run(bundle, media, "review-replication", secret, fixture=True)

if primary:
    # Only peer topology is required on the primary.
    config["nodes"][1].pop("password")
receipt = render(config)
assert receipt == {"host":host,"formula":"hana.enable_"+("primary" if primary else "secondary"),
                   "operation":"hana."+("sr_primary_enabled" if primary else "sr_secondary_registered"),
                   "site":"SITEA" if primary else "SITEB"}
empty = SimpleNamespace(returncode=0, stdout=b'{"local": {}}')
with patch("guest.subprocess.run", return_value=empty):
    try:
        rendered_replication([],json.loads((bundle/"inventory.json").read_text()),host,config)
    except ValueError:
        pass
    else:
        raise AssertionError("A successful native render with no replication state reached activation")
for case in ("absent-primary","absent-secondary","misbound-peer","wrong-instance","swapped-role","duplicate-node",
             "missing-peer","same-site","wrong-mode-selector","missing-mode","wrong-mode","repeated-instance"):
    bad = deepcopy(config)
    first, second = bad["nodes"]
    if case == "absent-primary": first.pop("primary")
    if case == "absent-secondary": second.pop("secondary")
    if case == "misbound-peer": second["secondary"]["remote_host"] = "unselected"
    if case == "wrong-instance": second["secondary"]["remote_instance"] = "02"
    if case == "swapped-role": first["secondary"] = first.pop("primary")
    if case == "duplicate-node": bad["nodes"].append(first)
    if case == "missing-peer": bad["nodes"].pop()
    if case == "same-site": second["secondary"]["name"] = "sitea"
    if case == "wrong-mode-selector": first["system_replication"] = {"system_replication_options":"Secondary"}
    if case == "missing-mode": second["secondary"].pop("operation_mode")
    if case == "wrong-mode": second["secondary"]["replication_mode"] = "local"
    if case == "repeated-instance": second["instance"] = "99"
    with patch("guest.subprocess.run",side_effect=AssertionError("Invalid HA input reached Salt")):
        try:
            render(bad)
        except ValueError:
            pass
        else:
            raise AssertionError("Accepted invalid HANA topology: " + case)
print(host,receipt["operation"],receipt["site"],"passed native Salt rendering and twelve pre-invocation rejections.")
