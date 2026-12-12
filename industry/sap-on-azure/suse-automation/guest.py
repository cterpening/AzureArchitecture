"""Apply a SUSE automation bundle locally on its selected Azure SAP guest."""
import argparse
from contextlib import contextmanager
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import xml.etree.ElementTree as ET
from tempfile import TemporaryDirectory
from urllib.request import build_opener, ProxyHandler, Request

from bundle import bundle_digest
from inventory import SHARE

VENDOR = {"hana":"hana", "hana-secondary":"hana", "ascs":"netweaver", "ers":"netweaver", "pas":"netweaver", "aas":"netweaver"}


def verified_media(inv, mount, fixture):
    target = mount.resolve(strict=True)
    if not os.statvfs(target).f_flag & os.ST_RDONLY:
        raise ValueError("The media filesystem must be mounted read-only.")
    if not fixture:
        share = SHARE.fullmatch(inv["mediaShareId"])
        native = json.loads(subprocess.check_output(["findmnt","--json","--target",str(target),"--output","TARGET,SOURCE,FSTYPE"]))
        item, = native["filesystems"]
        expected = f"//{share[3]}.file.core.windows.net/{share[4]}"
        if item["source"].lower() != expected.lower() or item["fstype"] != "cifs" or Path(item["target"]) != target:
            raise ValueError("Mount the approved Azure Files SMB share at this exact path.")
    for name, digest in inv["media"].items():
        path = target / name
        if path.resolve(strict=True) != path or not path.is_relative_to(target) or not path.is_file():
            raise ValueError("Media file outside the approved share or symbolic link.")
        with path.open("rb") as stream:
            actual = sha256()
            for chunk in iter(lambda: stream.read(1024*1024), b""):
                actual.update(chunk)
        if actual.hexdigest() != digest:
            raise ValueError("SAP media does not match the approved digest: " + name)


def azure_guest(node):
    os_release = Path("/etc/os-release").read_text()
    product = ET.parse("/etc/products.d/baseproduct").getroot()
    product_name = product.findtext(".//name", default="").lower()
    cpe = product.findtext(".//cpeid", default="").lower()
    suse_sap = product_name in {"sles_sap","sle-module-sap-applications"} or "sles_sap" in cpe or "sles-for-sap" in cpe
    if not re.search(r'^ID=["\']?sles(?:_sap|-sap)?["\']?$', os_release, re.M) or not suse_sap:
        raise ValueError("Licensed execution requires SUSE Linux Enterprise Server for SAP Applications.")
    call = Request("http://169.254.169.254/metadata/instance/compute?api-version=2021-02-01",
                   headers={"Metadata":"true"})
    with build_opener(ProxyHandler({})).open(call, timeout=4) as response:
        compute = json.load(response)
    if compute["resourceId"].lower() != node["id"].lower() or compute["vmId"].lower() != node["vmGuid"]:
        raise ValueError("The guest IMDS resource identity differs from the selected Azure VM generation.")


def base_pillar(inv, host):
    node = inv["hosts"][host]
    formula = VENDOR[node["role"]]
    solution = "HANA" if formula == "hana" else "NETWEAVER"
    return {"sap_pilot":{"host":host,"role":node["role"],"sid":inv["sid"],"instance":node["instance"],
                         "vmId":node["id"],"vmGuid":node["vmGuid"],"imageVersion":node["imageVersion"],
                         "address":node["address"],"region":inv["region"],
                         "mediaShareId":inv["mediaShareId"],"media":inv["media"]},
            formula:{"saptune_solution":solution,"ha_enabled":inv["ha"],"monitoring_enabled":True,
                     "nodes":[{"host":host,"sid":inv["sid"],"instance":node["instance"],"sap_instance":node["role"]}]}}


def verify_vendor_media(section, inv, mount):
    approved = {(mount / name).resolve(strict=True) for name in inv["media"]}
    keys = {"software_path","hana_archive_file","hana_client_archive_file","sapcar_exe_file",
            "swpm_folder","swpm_sar_file","sapexe_folder","additional_dvds"}
    values = []
    def collect(data):
        if isinstance(data,dict):
            for key, value in data.items():
                if key in keys:
                    values.extend(value if isinstance(value,list) else [value])
                else:
                    collect(value)
        elif isinstance(data,list):
            for value in data:
                collect(value)
    collect(section)
    if not values:
        raise ValueError("Provide the selected archive or extracted install media in the approved pillar.")
    for name in values:
        path = Path(name)
        if not path.is_absolute() or path != path.resolve(strict=True) or not path.is_relative_to(mount.resolve()):
            raise ValueError("Vendor source media must reside on the verified mount.")
        if path.is_dir():
            entries = list(path.rglob("*"))
            if any(p.is_symlink() for p in entries):
                raise ValueError("Symlink in an extracted media directory.")
            files = {p for p in entries if p.is_file()}
        else:
            files = {path}
        if not files or not files <= approved:
            raise ValueError("Vendor media directory or archive has unapproved contents.")


def matches_instance(value, instance):
    return type(value) in (int, str) and re.fullmatch("[0-9]{1,2}",str(value)) is not None and str(value).zfill(2) == instance


def validate_hana_replication(inv, nodes):
    if not inv["ha"]:
        if any("primary" in node or "secondary" in node for node in nodes):
            raise ValueError("A single-node HANA inventory cannot activate system replication.")
        return
    expected = {name: guest for name, guest in inv["hosts"].items() if VENDOR[guest["role"]] == "hana"}
    pair = {node["host"]: node for node in nodes}
    if len(pair) != len(nodes) or pair.keys() != expected.keys():
        raise ValueError("Bind exactly one HANA pillar entry to each selected replication guest.")
    sites = {}
    for hostname, guest in expected.items():
        node = pair[hostname]
        role = "primary" if guest["role"] == "hana" else "secondary"
        other = "secondary" if role == "primary" else "primary"
        settings = node.get(role)
        if not isinstance(settings,dict) or other in node or not matches_instance(node.get("instance"),guest["instance"]):
            raise ValueError("HANA replication role and instance must match the selected Azure guest.")
        if not re.fullmatch(r"[A-Za-z0-9_-]+", str(settings.get("name") or "")):
            raise ValueError("Provide the HANA replication site name.")
        if node.get("install_checkbox") is False or node.get("add_exporter") is False:
            raise ValueError("The selected HANA install and exporter must be enabled.")
        selector = node.get("system_replication",{}).get("system_replication_options",role.title())
        if selector != role.title():
            raise ValueError("The SUSE replication selector disagrees with the selected role.")
        sites[role] = (hostname, settings)
    primary_host, primary = sites["primary"]
    _, secondary = sites["secondary"]
    if (primary["name"].casefold() == secondary["name"].casefold() or secondary.get("remote_host") != primary_host
            or not matches_instance(secondary.get("remote_instance"),expected[primary_host]["instance"])
            or secondary.get("replication_mode") not in ("sync","syncmem","async")
            or secondary.get("operation_mode") not in ("logreplay","logreplay_readaccess","delta_datashipping")):
        raise ValueError("Bind the secondary site and replication modes to the selected primary host and instance.")


def licensed_pillar(path, inv, host, mount):
    if path.is_symlink() or path.stat().st_uid != 0 or path.stat().st_mode & 0o077:
        raise ValueError("Use a root-owned, owner-only vendor pillar supplied by your protected configuration.")
    contents = json.loads(path.read_text())
    node = inv["hosts"][host]
    formula = VENDOR[node["role"]]
    if set(contents) - {formula, "cluster"}:
        raise ValueError("Unexpected vendor pillar sections.")
    native = contents[formula]
    if native.get("ha_enabled") is not inv["ha"] or native.get("monitoring_enabled") is not True:
        raise ValueError("The approved vendor profile must match HA and include monitoring.")
    expected_hosts = {k for k,v in inv["hosts"].items() if VENDOR[v["role"]] == formula}
    if {n["host"] for n in native["nodes"]} - expected_hosts:
        raise ValueError("Vendor pillars must use approved guest names.")
    for n in native["nodes"]:
        if str(n["sid"]).upper() != inv["sid"]:
            raise ValueError("Unexpected SAP SID in vendor pillar.")
    if formula == "hana":
        validate_hana_replication(inv,native["nodes"])
    chosen = [n for n in native["nodes"] if n["host"] == host and matches_instance(n.get("instance"),node["instance"])]
    if formula == "hana" and inv["ha"] and not any(n.get("password") for n in chosen):
        raise ValueError("The selected HANA replication guest needs its protected runtime credentials.")
    if formula == "hana" and not any(n.get("exporter") for n in chosen):
        raise ValueError("Provide a release-approved exporter configuration for the selected instance.")
    if formula == "hana" and not any(n.get("install") for n in chosen):
        raise ValueError("Missing HANA installation details for the selected instance.")
    if formula == "netweaver" and (native.get("clean_nfs") is not False or
            not any(n.get("sap_instance") == node["role"] for n in chosen)):
        raise ValueError("Keep shared SAP data and bind the selected NetWeaver instance.")
    if formula == "netweaver" and native.get("installation_folder") != "/var/tmp/sap-pilot-"+inv["sid"].lower()+"/swpm":
        raise ValueError("Use the dedicated disposable SWPM work directory.")
    verify_vendor_media(native, inv, mount)
    return {**contents,"sap_pilot":base_pillar(inv,host)["sap_pilot"]}


def rendered_replication(args, inv, host, native):
    primary = inv["hosts"][host]["role"] == "hana"
    role = "primary" if primary else "secondary"
    operation = "sr_primary_enabled" if primary else "sr_secondary_registered"
    node, = [item for item in native["nodes"] if item["host"] == host]
    state = "hana.enable_" + role
    result = subprocess.run([*args,"state.show_sls",state], capture_output=True, timeout=90)
    if result.returncode:
        raise ValueError("The SUSE HANA replication formula failed to render for the selected host.")
    states = json.loads(result.stdout)["local"]
    site = node[role]["name"]
    entries = states.get(site, {}).get("hana", []) if isinstance(states,dict) else []
    values = {key: value for entry in entries if isinstance(entry,dict) for key,value in entry.items()}
    if (operation not in entries or str(values.get("sid","")).upper() != inv["sid"] or
            not matches_instance(values.get("inst"),inv["hosts"][host]["instance"]) or not values.get("password")):
        raise ValueError("The vendor formula did not render the selected HANA replication operation.")
    if not primary:
        if not values.get("primary_pass"):
            raise ValueError("The secondary registration is missing its protected primary credential.")
        settings = node[role]
        for key in ("remote_host","remote_instance","operation_mode","replication_mode"):
            actual, expected = values.get(key), settings[key]
            if key == "remote_instance":
                actual, expected = str(actual).zfill(2), str(expected).zfill(2)
            if actual != expected:
                raise ValueError("The rendered secondary registration does not match its selected primary.")
    return {"host":host,"formula":state,"operation":"hana."+operation,"site":site}


@contextmanager
def salt_config(bundle, host, pillar):
    with TemporaryDirectory() as directory:
        root = Path(directory)
        (root/"pillar").mkdir()
        (root/"pillar"/"top.sls").write_text(json.dumps({"base":{host:["approved"]}}))
        (root/"pillar"/"approved.sls").write_text(json.dumps(pillar))
        config = {"id":host, "file_client":"local", "file_roots":{"base":[str((bundle/"states").resolve())]},
                  "pillar_roots":{"base":[str(root/"pillar")]}, "cachedir":str(root/"cache"),
                  "pki_dir":str(root/"pki"), "sock_dir":str(root/"sock"), "log_file":str(root/"salt.log")}
        (root/"minion").write_text(json.dumps(config))
        yield ["salt-call","--local","--config-dir",directory,"--retcode-passthrough","--out=json"]


def run(bundle, media, operation, secret=None, fixture=False, expected_digest=None):
    if not fixture or expected_digest is not None:
        if not expected_digest or bundle_digest(bundle) != expected_digest:
            raise ValueError("Bundle digest differs from the independently approved generation.")
    inv = json.loads((bundle/"inventory.json").read_text())
    host = socket.gethostname().split(".")[0].lower()
    if host not in inv["hosts"]:
        raise ValueError("Current guest is outside the selected inventory.")
    if fixture and operation in ("install","cluster"):
        raise ValueError("Use a registered Azure SLES for SAP guest for native activation.")
    node = inv["hosts"][host]
    if not fixture:
        azure_guest(node)
    verified_media(inv, media, fixture)
    formula = VENDOR[node["role"]]
    pillar = base_pillar(inv, host)
    if operation == "review-replication" and (formula != "hana" or not inv["ha"]):
        raise ValueError("Select an HA HANA guest for a native replication review.")
    if operation in ("install","cluster","review-replication"):
        if secret is None:
            raise ValueError("Provide the protected product-specific vendor pillar.")
        pillar = licensed_pillar(secret,inv,host,media)
    elif secret is not None:
        raise ValueError("Only native activation uses the protected vendor pillar.")
    if operation == "cluster" and (not inv["ha"] or node["role"] not in ("hana","hana-secondary","ascs","ers") or not pillar.get("cluster")):
        raise ValueError("Native cluster activation requires an HA peer and approved cluster pillar.")
    if operation == "layout" and formula != "netweaver":
        raise ValueError("The native NetWeaver instance layout belongs to application-tier nodes.")
    if operation == "cluster":
        cluster = pillar["cluster"]
        peer_roles = {"hana","hana-secondary"} if formula == "hana" else {"ascs","ers"}
        peers = {h for h, n in inv["hosts"].items() if n["role"] in peer_roles}
        if cluster.get("init") not in peers or cluster.get("remove"):
            raise ValueError("Select the matching HA pair for initialization and retain all peer nodes.")
    command, state = {"prepare":("state.apply","sap_pilot"),"review":("state.show_sls",formula+".saptune"),
                      "layout":("state.apply","netweaver.setup.mount"),
                      "review-replication":("state.show_sls",formula),
                      "install":("state.apply",formula),"cluster":("state.apply","cluster")}[operation]
    with salt_config(bundle,host,pillar) as args:
        if inv["ha"] and formula == "hana" and operation in ("install","cluster","review-replication"):
            receipt = rendered_replication(args, inv, host, pillar[formula])
            if operation == "review-replication":
                return receipt
        if operation in ("install","cluster"):
            sync = subprocess.run([*args,"saltutil.sync_all"],capture_output=True)
            if sync.returncode:
                raise RuntimeError("Salt could not sync the pinned SUSE custom modules.")
        result = subprocess.run([*args,command,state],capture_output=True,timeout=14400)
        if result.returncode:
            # Native state return data can contain credentials supplied to the installer.
            raise RuntimeError(f"Salt {command} {state} failed with status {result.returncode}.")
        states = json.loads(result.stdout)["local"]
        if not isinstance(states,dict) or not states:
            raise ValueError("No Salt states matched this guest.")
        if operation == "review":
            expected = next((body for key,body in states.items() if key.startswith("apply_saptune_solution_")), {})
            if "saptune" not in expected:
                raise ValueError("SUSE formula failed to compile the guest tuning solution.")
            return {"host":host,"formula":state,"stateCount":len(states)}
        if not all(s.get("result") is True for s in states.values()):
            raise ValueError("One or more Salt states failed.")
        return {"host":host,"formula":state,"stateCount":len(states),"changes":sum(bool(s["changes"]) for s in states.values())}


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("operation",choices=["prepare","review","review-replication","layout","install","cluster"])
    p.add_argument("bundle",type=Path)
    p.add_argument("media",type=Path)
    p.add_argument("--vendor-pillar",type=Path)
    p.add_argument("--expected-bundle",help="Approved SHA-256 emitted by bundle.py")
    p.add_argument("--fixture",action="store_true",help="Local preparation and native render on a disposable Linux guest")
    a = p.parse_args()
    print(json.dumps(run(a.bundle,a.media,a.operation,a.vendor_pillar,a.fixture,a.expected_bundle)))
