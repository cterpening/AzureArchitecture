"""Prepare matching Terraform and Bicep settings for the hub, perimeter, and existing production SAP root."""

import argparse
import base64
import ipaddress
import json
from pathlib import Path
import re
import ssl
from uuid import UUID


def prepare(c, pubkey, certificate):
    if not re.fullmatch(
        r"(?:ssh-rsa|ssh-ed25519) [A-Za-z0-9+/]+=*(?: [^\r\n]+)?", pubkey
    ):
        raise ValueError("Supply a single-line public SSH key.")
    ca = base64.b64encode(ssl.PEM_cert_to_DER_cert(certificate)).decode()

    def parts(value, kind):
        prefix = r"/subscriptions/([0-9a-f-]{36})/resourceGroups/([^/]+)"
        match = re.fullmatch(prefix + kind, value, re.I)
        if not match:
            raise ValueError("Invalid Azure resource ID: " + value)
        UUID(match[1])
        return match

    hub = parts(
        c["hub_vnet_id"], r"/providers/Microsoft\.Network/virtualNetworks/([^/]+)"
    )
    spoke = parts(c["workload_resource_group_id"], "")
    app = parts(
        c["production_subnet_id"],
        r"/providers/Microsoft\.Network/virtualNetworks/([^/]+)/subnets/([^/]+)",
    )
    if hub[1].lower() == spoke[1].lower() or app[1].lower() != spoke[1].lower():
        raise ValueError("Use separate connectivity and SAP workload subscriptions.")
    waf, prod, perimeter = [
        ipaddress.IPv4Network(c[k])
        for k in ("waf_cidr", "production_cidr", "perimeter_cidr")
    ]
    if any(
        a.overlaps(b) for a, b in ((waf, prod), (waf, perimeter), (prod, perimeter))
    ):
        raise ValueError("The WAF, application and perimeter subnets must not overlap.")

    def addresses(values, net):
        for value in values:
            ip = ipaddress.IPv4Address(value)
            if ip not in net or ip in [net[0], net[1], net[2], net[3], net[-1]]:
                raise ValueError(f"{value} is outside the usable range of {net}")

    if len(c["dispatcher_ips"]) != 2 or len(
        set(c["dispatcher_ips"] + c["sap_app_ips"])
    ) != len(c["dispatcher_ips"] + c["sap_app_ips"]):
        raise ValueError(
            "Reserve two unique dispatcher addresses distinct from all application hosts."
        )
    addresses(c["dispatcher_ips"] + c["sap_app_ips"], prod)
    addresses([c["router_ip"], c["connector_ip"]], perimeter)
    if c["router_ip"] == c["connector_ip"] or not c["sap_app_ips"]:
        raise ValueError(
            "Separate the router and connector, and name the private SAP targets."
        )
    if not c["vendor_networks"] or any(
        ipaddress.IPv4Network(p).prefixlen == 0 for p in c["vendor_networks"]
    ):
        raise ValueError("Specify the SAP support network's authorized CIDRs.")
    hosts = [c["hostname"], *c["btp_hosts"]]
    if not c["btp_hosts"] or any(
        not re.fullmatch(
            r"(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}", n
        )
        for n in hosts
    ):
        raise ValueError(
            "Use only explicit DNS host names for the SAP frontend and BTP endpoints."
        )
    shared = {
        k: c[k]
        for k in (
            "name",
            "region",
            "firewall_private_ip",
            "router_ip",
            "connector_ip",
            "vendor_networks",
            "sap_app_ips",
        )
    }
    edge = {
        **shared,
        **{
            k: c[k]
            for k in (
                "waf_subnet",
                "firewall_policy_id",
                "firewall_public_ip",
                "secret_uri",
                "secret_resource_id",
                "hostname",
                "dispatcher_ips",
                "btp_hosts",
                "rule_group_priority",
            )
        },
        "hub_resource_group": hub[2],
        "hub_vnet_name": hub[3],
        "workspace_id": c["hub_workspace_id"],
        "perimeter_vnet_id": c["workload_resource_group_id"]
        + "/providers/Microsoft.Network/virtualNetworks/"
        + c["perimeter_network"],
    }
    site = {
        **shared,
        **{
            k: c[k]
            for k in (
                "hub_vnet_id",
                "production_subnet_id",
                "perimeter_network",
                "perimeter_cidr",
                "gallery_image_ids",
            )
        },
        "resource_group": spoke[2],
        "dispatchers": c["dispatcher_ips"],
        "production_subnet_cidr": c["production_cidr"],
        "workspace_id": c["workload_workspace_id"],
        "size": c["vm_size"],
    }
    inbound = {
        k: c[k]
        for k in (
            "router_ip",
            "connector_ip",
            "sap_app_ips",
            "perimeter_cidr",
            "dispatcher_ips",
        )
    }
    inbound.update(gateway_subnet=c["waf_cidr"], firewall_ip=c["firewall_private_ip"])
    return {
        "hub": {"edge": edge, "backend_ca_der_base64": ca},
        "workload": {"site": site, "ssh_public_key": pubkey},
        "production": {"internet_edge": inbound},
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("config", "ssh-key", "backend-ca", "directory"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    params = prepare(
        json.loads(args.config.read_text(encoding="utf-8")),
        args.ssh_key.read_text().strip(),
        args.backend_ca.read_text(encoding="ascii"),
    )
    args.directory.mkdir(exist_ok=True, parents=True)
    names = {
        "backend_ca_der_base64": "backendCaDerBase64",
        "ssh_public_key": "sshPublicKey",
        "internet_edge": "internetEdge",
    }
    for role, values in params.items():
        (args.directory / (role + ".tfvars.json")).write_text(
            json.dumps(values, indent=2) + "\n", encoding="utf-8"
        )
        bicep = {
            "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
            "contentVersion": "1.0.0.0",
            "parameters": {names.get(k, k): {"value": v} for k, v in values.items()},
        }
        (args.directory / (role + ".parameters.json")).write_text(
            json.dumps(bicep, indent=2) + "\n", encoding="utf-8"
        )


if __name__ == "__main__":
    main()
