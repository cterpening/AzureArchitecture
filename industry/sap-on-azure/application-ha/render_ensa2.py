"""Render a fenced SUSE ENSA2 cluster using the actual application-tier deployment outputs."""

import argparse
import ipaddress
import json
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET
from uuid import UUID

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "hana-scale-up"))
from render_cluster import attributes, fenced_cluster, primitive, write_cluster


def application_inventory(raw):
    for key in ("sap_application_cluster", "sapApplicationCluster"):
        if key in raw:
            raw = raw[key]["value"]
            break
    if not isinstance(raw, dict) or raw.get("product") not in ("s4hana", "bw4hana"):
        raise ValueError("Supply a deployed S/4HANA or BW/4HANA application profile.")
    UUID(raw["subscription"])
    sid = raw["sid"]
    if not re.fullmatch(r"[A-Z][A-Z0-9]{2}", sid) or not re.fullmatch(
        r"[\w.()-]{1,90}", raw["resource_group"]
    ):
        raise ValueError("Invalid SAP SID or Azure resource group")
    if not re.fullmatch(r"\d{2}", raw["ascs_instance"]) or not re.fullmatch(
        r"\d{2}", raw["ers_instance"]
    ):
        raise ValueError("Use the configured two-digit instances.")
    if (
        raw["ascs_instance"] == raw["ers_instance"]
        or raw["ascs_probe"] != 62100 + int(raw["ascs_instance"])
        or raw["ers_probe"] != 62100 + int(raw["ers_instance"])
    ):
        raise ValueError(
            "Use distinct ASCS and ERS instances with their corresponding load-balancer probes."
        )
    nodes = raw["nodes"]
    if len(nodes) != 2 or any(
        not re.fullmatch("[A-Za-z][A-Za-z0-9-]{0,12}", n["hostname"])
        or not re.fullmatch("[A-Za-z0-9-]{1,64}", n["vm_name"])
        for n in nodes
    ):
        raise ValueError("The peer map requires two real OS and VM host names.")
    if any(len({n[k].lower() for n in nodes}) != 2 for k in ("hostname", "vm_name")):
        raise ValueError("The two central services nodes must be distinct.")
    addresses = [
        ipaddress.IPv4Address(x)
        for x in (
            raw["ascs_ip"],
            raw["ers_ip"],
            raw["web_ip"],
            *[n["address"] for n in nodes],
        )
    ]
    if len(set(addresses)) != 5:
        raise ValueError(
            "Central services, Web Dispatcher and host addresses must be distinct."
        )
    source, sep, path = raw["shared_export"].partition(":")
    ipaddress.IPv4Address(source)
    if not sep or not re.fullmatch(r"/[\w/-]+", path) or ".." in path.split("/"):
        raise ValueError("Supply the protected NFSv4.1 export for this SAP system.")
    return raw


def render(raw, directory):
    data = application_inventory(raw)
    doc = fenced_cluster(data)
    resources = doc.find("configuration/resources")
    sid = data["sid"]
    for role in ("ASCS", "ERS"):
        key = role.lower()
        instance = role + data[key + "_instance"]
        host = sid.lower() + key
        group = ET.SubElement(resources, "group", id=key + "-group")
        primitive(
            group,
            key + "-files",
            ("ocf", "heartbeat", "Filesystem"),
            {
                "device": data["shared_export"].rstrip("/") + "/instances/" + instance,
                "directory": f"/usr/sap/{sid}/{instance}",
                "fstype": "nfs4",
                "options": "vers=4.1,hard,timeo=600,retrans=2",
            },
            [("start", 0, 120), ("stop", 0, 200), ("monitor", 20, 40)],
        )
        primitive(
            group,
            key + "-ip",
            ("ocf", "heartbeat", "IPaddr2"),
            {"ip": data[key + "_ip"], "cidr_netmask": "32"},
            [("monitor", 10, 20)],
        )
        primitive(
            group,
            key + "-probe",
            ("ocf", "heartbeat", "azure-lb"),
            {"port": data[key + "_probe"]},
            [("monitor", 10, 20)],
        )
        instance_name = f"{sid}_{instance}_{host}"
        params = {
            "InstanceName": instance_name,
            "START_PROFILE": f"/sapmnt/{sid}/profile/{instance_name}",
            "AUTOMATIC_RECOVER": "false",
        }
        if role == "ERS":
            params["IS_ERS"] = "true"
        agent = primitive(
            group,
            key + "-sap",
            ("ocf", "heartbeat", "SAPInstance"),
            params,
            [("start", 0, 600), ("stop", 0, 600), ("monitor", 11, 60)],
        )
        attributes(
            agent,
            "meta_attributes",
            {"resource-stickiness": "1000", "migration-threshold": "3"},
        )
    constraints = doc.find("configuration/constraints")
    ET.SubElement(
        constraints,
        "rsc_colocation",
        {
            "id": "separate-central-services",
            "rsc": "ers-group",
            "with-rsc": "ascs-group",
            "score": "-5000",
        },
    )
    ET.SubElement(
        constraints,
        "rsc_order",
        {
            "id": "recover-ascs-before-ers-stop",
            "first": "ascs-sap",
            "first-action": "start",
            "then": "ers-sap",
            "then-action": "stop",
            "symmetrical": "false",
            "kind": "Optional",
        },
    )
    write_cluster(data, directory, doc, "ascs-" + sid.lower())
    ms_port = "43" + data["ascs_instance"]
    (directory / "default.pfl.fragment").write_text(
        "enq/enable = TRUE\n"
        f"enq/serverhost = {sid.lower()}ascs\nenq/serverinst = {data['ascs_instance']}\nenq/serverport = 39{data['ascs_instance']}\n"
        f"enq/replicatorhost = {sid.lower()}ers\nenq/replicatorinst = {data['ers_instance']}\nenq/replicatorport = 39{data['ers_instance']}\n",
        encoding="utf-8",
    )
    (directory / "message-server.pfl.fragment").write_text(
        f"ms/server_port_0 = PROT=HTTPS,PORT={ms_port}\n", encoding="utf-8"
    )
    (directory / "web-dispatcher.pfl.fragment").write_text(
        "icm/server_port_0 = PROT=HTTPS,PORT=443\n"
        f"wdisp/system_0 = SID={sid}, MSHOST={sid.lower()}ascs, MSSPORT={ms_port}, SSL_ENCRYPT=2, CONFIG_PROTOCOL=https\n"
        "wdisp/ssl_encrypt = 2\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--outputs", type=Path, required=True)
    p.add_argument("--directory", type=Path, required=True)
    args = p.parse_args()
    render(json.loads(args.outputs.read_text(encoding="utf-8-sig")), args.directory)
