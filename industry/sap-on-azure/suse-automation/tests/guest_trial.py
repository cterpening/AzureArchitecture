"""Runs inside one disposable guest with an immutable bundle and media mounted read-only."""
import json
from pathlib import Path
import socket
import sys

sys.path.insert(0,"/pilot")
from guest import base_pillar, licensed_pillar, run, verified_media

bundle, media = Path("/bundle"), Path("/sapmedia")
host = socket.gethostname()
inv = json.loads((bundle/"inventory.json").read_text())
role = inv["hosts"][host]["role"]


def trial(action):
    return run(bundle, media, action, fixture=True)


def reject(function):
    try:
        function()
    except (ValueError, FileNotFoundError):
        return
    raise AssertionError("Expected rejection")


first = trial("prepare")
second = trial("prepare")
assert first["changes"] == (2 if role == "hana" else 3) and second["changes"] == 0
config = Path("/etc/sap-automation/host.json")
assert json.loads(config.read_text())["role"] == role
config.write_text("{}\n")
assert trial("prepare")["changes"] == 1 and trial("prepare")["changes"] == 0
assert trial("review")["stateCount"] >= 2

changed = dict(inv,media={next(iter(inv["media"])):"a"*64})
reject(lambda: verified_media(changed, media, True))
reject(lambda: verified_media(inv, Path("/tmp"), True))
reject(lambda: trial("install"))
reject(lambda: run(bundle, media, "prepare", fixture=True, expected_digest="0"*64))
formula = "hana" if role == "hana" else "netweaver"
native_config = base_pillar(inv, host)[formula]
if formula == "hana":
    native_config.update(hana_archive_file="/sapmedia/HANA/approved.SAR")
    native_config["nodes"][0].update(install={"root_user":"root"}, exporter={"enabled":True})
else:
    native_config.update(clean_nfs=False,installation_folder="/var/tmp/sap-pilot-qas/swpm",swpm_sar_file="/sapmedia/NW/SWPM.SAR")
secret = Path("/tmp/licensed-pilot.json")
secret.write_text(json.dumps({formula:native_config}))
secret.chmod(0o600)
assert licensed_pillar(secret, inv, host, media)["sap_pilot"]["host"] == host
secret.chmod(0o644)
reject(lambda: licensed_pillar(secret, inv, host, media))
secret.chmod(0o600)
native_config["software_path"] = "/etc"
secret.write_text(json.dumps({formula:native_config}))
reject(lambda: licensed_pillar(secret, inv, host, media))

if role in ("pas","ascs"):
    native = trial("layout")
    assert native["changes"] == 1 and trial("layout")["changes"] == 0
    instance = "ASCS00" if role == "ascs" else "D01"
    directory = Path("/usr/sap/QAS")/instance
    directory.rmdir()
    assert trial("layout")["changes"] == 1 and directory.is_dir() and trial("layout")["changes"] == 0
print(f"{host} {role} passed Salt preparation, idempotence, drift repair, vendor render and media rejection.")
