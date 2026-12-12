"""Render a two-node SUSE HANA SR-angi Pacemaker configuration from deployed Azure resource outputs."""

import argparse
import ipaddress
import json
from pathlib import Path
import re
from uuid import UUID
import xml.etree.ElementTree as ET


def checked_inventory(document):
    if "hana_cluster" in document:
        document = document["hana_cluster"]["value"]
    elif "hanaCluster" in document:
        document = document["hanaCluster"]["value"]
    if not isinstance(document, dict):
        raise ValueError("Deploy the HANA pair with fence_hana/fenceHana enabled.")
    data = document
    UUID(data["subscription"])
    if not re.fullmatch(r"[A-Z][A-Z0-9]{2}", data["sid"]) or data["instance"] != "00":
        raise ValueError("Supply a three-character SAP SID and HANA instance 00.")
    if (
        not re.fullmatch(r"[\w.()-]{1,90}", data["resource_group"])
        or data["probe_port"] != 62500
    ):
        raise ValueError(
            "Use the resource group and HANA probe from the fenced deployment."
        )
    nodes = data["nodes"]
    if len(nodes) != 2:
        raise ValueError("Scale-up HANA system replication requires two nodes.")
    for node in nodes:
        if not re.fullmatch(
            r"[a-z][a-z0-9-]{0,12}", node["hostname"]
        ) or not re.fullmatch(r"[a-zA-Z0-9-]{1,64}", node["vm_name"]):
            raise ValueError(
                "Use the actual distinct SAP OS hostname and Azure VM name."
            )
    for key in ("hostname", "vm_name", "address"):
        if len({n[key].lower() for n in nodes}) != 2:
            raise ValueError(
                "Cluster members must have distinct hostnames, VM names and private addresses."
            )
    ips = [
        ipaddress.IPv4Address(ip)
        for ip in [data["virtual_ip"], *[n["address"] for n in nodes]]
    ]
    if len(set(ips)) != 3 or any(
        ip.is_multicast or ip.is_unspecified or ip.is_loopback for ip in ips
    ):
        raise ValueError(
            "The virtual IP and two database addresses must be distinct usable unicast addresses."
        )
    return data


def attributes(element, kind, values):
    ident = element.get("id") + "-" + kind
    group = ET.SubElement(element, kind, id=ident)
    for name, value in values.items():
        ET.SubElement(
            group, "nvpair", id=ident + "-" + name, name=name, value=str(value)
        )
    return group


def primitive(parent, name, agent, params, operations):
    klass, provider, agent_type = agent
    attrs = {"id": name, "class": klass, "type": agent_type}
    if provider:
        attrs["provider"] = provider
    resource = ET.SubElement(parent, "primitive", attrs)
    attributes(resource, "instance_attributes", params)
    ops = ET.SubElement(resource, "operations")
    for operation, interval, timeout, *role in operations:
        attrs = dict(
            id=f"{name}-{operation}-{interval}",
            name=operation,
            interval=str(interval) + "s",
            timeout=str(timeout) + "s",
        )
        if role:
            attrs["role"] = role[0]
        ET.SubElement(ops, "op", attrs)
    return resource


def fenced_cluster(data):
    doc = ET.Element(
        "cib",
        {
            "epoch": "1",
            "num_updates": "0",
            "admin_epoch": "0",
            "validate-with": "pacemaker-3.8",
            "crm_feature_set": "3.17.4",
        },
    )
    config = ET.SubElement(doc, "configuration")
    settings = ET.SubElement(
        ET.SubElement(config, "crm_config"),
        "cluster_property_set",
        id="sap-cluster-settings",
    )
    for name, val in (
        ("stonith-enabled", "true"),
        ("stonith-timeout", "900s"),
        ("startup-fencing", "true"),
        ("no-quorum-policy", "stop"),
        ("maintenance-mode", "true"),
        ("priority-fencing-delay", "30s"),
    ):
        ET.SubElement(settings, "nvpair", id="property-" + name, name=name, value=val)
    nodes = ET.SubElement(config, "nodes")
    for i, node in enumerate(data["nodes"], 1):
        ET.SubElement(nodes, "node", id=str(i), uname=node["hostname"])
    res = ET.SubElement(config, "resources")
    fence_map = ";".join(n["hostname"] + ":" + n["vm_name"] for n in data["nodes"])
    primitive(
        res,
        "azure-fence",
        ("stonith", None, "fence_azure_arm"),
        {
            "msi": "true",
            "resourceGroup": data["resource_group"],
            "subscriptionId": data["subscription"],
            "pcmk_host_check": "static-list",
            "pcmk_host_map": fence_map,
            "pcmk_delay_max": "15s",
            "power_timeout": "240",
        },
        [("monitor", 3600, 120)],
    )
    ET.SubElement(config, "constraints")
    ET.SubElement(doc, "status")
    return doc


def cib(data):
    doc = fenced_cluster(data)
    res = doc.find("configuration/resources")
    sap = {"SID": data["sid"], "InstanceNumber": data["instance"]}
    topology = ET.SubElement(res, "clone", id="hana-topology")
    primitive(
        topology,
        "topology-agent",
        ("ocf", "suse", "SAPHanaTopology"),
        sap,
        [("start", 0, 600), ("stop", 0, 300), ("monitor", 50, 600)],
    )
    attributes(
        topology,
        "meta_attributes",
        {"clone-max": "2", "clone-node-max": "1", "interleave": "true"},
    )
    controller = ET.SubElement(res, "clone", id="hana-system")
    core = primitive(
        controller,
        "hana-controller",
        ("ocf", "suse", "SAPHanaController"),
        sap
        | {
            "PREFER_SITE_TAKEOVER": "true",
            "DUPLICATE_PRIMARY_TIMEOUT": "7200",
            "AUTOMATED_REGISTER": "false",
        },
        [
            ("start", 0, 3600),
            ("stop", 0, 3600),
            ("promote", 0, 3600),
            ("demote", 0, 320),
            ("monitor", 60, 700, "Promoted"),
            ("monitor", 61, 700, "Unpromoted"),
        ],
    )
    attributes(core, "meta_attributes", {"priority": "100"})
    attributes(
        controller,
        "meta_attributes",
        {
            "promotable": "true",
            "clone-max": "2",
            "clone-node-max": "1",
            "promoted-max": "1",
            "promoted-node-max": "1",
            "interleave": "true",
            "notify": "true",
        },
    )
    ipgroup = ET.SubElement(res, "group", id="primary-endpoint")
    primitive(
        ipgroup,
        "hana-vip",
        ("ocf", "heartbeat", "IPaddr2"),
        {"ip": data["virtual_ip"], "cidr_netmask": "32"},
        [("start", 0, 60), ("monitor", 10, 20)],
    )
    primitive(
        ipgroup,
        "azure-probe",
        ("ocf", "heartbeat", "azure-lb"),
        {"port": data["probe_port"]},
        [("monitor", 10, 20)],
    )
    rules = doc.find("configuration/constraints")
    ET.SubElement(
        rules,
        "rsc_colocation",
        {
            "id": "endpoint-on-primary",
            "rsc": "primary-endpoint",
            "with-rsc": "hana-system",
            "with-rsc-role": "Promoted",
            "score": "INFINITY",
        },
    )
    ET.SubElement(
        rules,
        "rsc_order",
        {
            "id": "topology-first",
            "first": "hana-topology",
            "then": "hana-system",
            "kind": "Mandatory",
        },
    )
    return doc


def write_cluster(data, directory, doc, cluster_name):
    directory.mkdir(exist_ok=True, parents=True)
    ET.indent(doc)
    for file, node in (
        ("cluster.xml", doc),
        ("configuration.xml", doc.find("configuration")),
    ):
        ET.ElementTree(node).write(
            directory / file, encoding="utf-8", xml_declaration=True
        )
    nodes = "\n".join(
        f"  node {{\n    name: {n['hostname']}\n    nodeid: {i}\n    ring0_addr: {n['address']}\n  }}"
        for i, n in enumerate(data["nodes"], 1)
    )
    config = f"""totem {{
  version: 2
  cluster_name: {cluster_name}
  transport: knet
  crypto_cipher: aes256
  crypto_hash: sha256
  token: 30000
}}
nodelist {{
{nodes}
}}
quorum {{
  provider: corosync_votequorum
  two_node: 1
  wait_for_all: 1
}}
logging {{
  to_syslog: yes
}}
"""
    (directory / "corosync.conf").write_text(config, encoding="utf-8", newline="\n")


def render(document, directory):
    data = checked_inventory(document)
    write_cluster(data, directory, cib(data), "hana-" + data["sid"].lower())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--outputs", type=Path, required=True)
    parser.add_argument("--directory", type=Path, required=True)
    args = parser.parse_args()
    render(json.loads(args.outputs.read_text(encoding="utf-8-sig")), args.directory)
