"""Verify the target's HTTPS health and release before emitting a DNS parameter proposal."""
import argparse
import http.client
import json
from pathlib import Path
import re
import socket
import ssl
import sys


FIELDS = {"zone": "zone", "dns_resource_group": "dnsResourceGroup", "record_name": "recordName",
          "blue_target": "blueTarget", "green_target": "greenTarget"}
LABEL = re.compile(r"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?")


def validate_route(route):
    if not isinstance(route, dict) or set(route) != FIELDS.keys():
        raise ValueError("Supply just the fields in route.example.json.")
    if not all(isinstance(value, str) and value == value.strip() and value for value in route.values()):
        raise ValueError("Each route field needs a nonempty string.")
    alias = route["record_name"] + "." + route["zone"]
    targets = (route["blue_target"], route["green_target"])
    for hostname in (route["zone"], alias, *targets):
        labels = hostname.split(".")
        if len(hostname) > 253 or len(labels) < 2 or not all(LABEL.fullmatch(label) for label in labels):
            raise ValueError("Use lowercase DNS hostnames without ports or paths.")
    if not LABEL.fullmatch(route["record_name"]) or len({alias, *targets}) != 3:
        raise ValueError("Use a single record label and three distinct DNS names.")


def read_json(target, path, hostname):
    # Connect to the candidate while authenticating and routing the requested TLS/HTTP name.
    connection = http.client.HTTPSConnection(hostname, timeout=5)
    try:
        with socket.create_connection((target, 443), timeout=5) as raw:
            connection.sock = ssl.create_default_context().wrap_socket(raw, server_hostname=hostname)
        connection.request("GET", path, headers={"Accept": "application/json", "Cache-Control": "no-cache"})
        response = connection.getresponse()
        if response.status != 200:
            raise ValueError(f"{hostname}{path} returned HTTP {response.status}.")
        data = response.read(4097)
        if len(data) > 4096:
            raise ValueError(f"{hostname}{path} exceeded the health response limit.")
        return json.loads(data)
    finally:
        connection.close()


def proposal(route, slot, release, output_format, read=read_json):
    validate_route(route)
    if slot not in ("blue", "green") or output_format not in ("terraform", "bicep") or not release.strip():
        raise ValueError("Supply a slot, expected release and supported format.")
    target = route[slot + "_target"]
    for hostname in (target, route["record_name"] + "." + route["zone"]):
        health = read(target, "/health", hostname)
        if not isinstance(health, dict) or health.get("ready") is not True:
            raise ValueError(f"{target} is unready for {hostname}.")
        identity = read(target, "/release", hostname)
        if not isinstance(identity, dict) or identity.get("slot") != slot or identity.get("release") != release:
            raise ValueError(f"{target} did not serve expected {slot}/{release} for {hostname}.")
    if output_format == "terraform":
        return {"release_dns": {**route, "active_slot": slot}}
    params = {camel: route[key] for key, camel in FIELDS.items()}
    return {"$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
            "contentVersion": "1.0.0.0", "parameters": {"releaseDns": {"value": {**params, "activeSlot": slot}}}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--route", required=True, type=Path)
    parser.add_argument("--to", required=True, choices=("blue", "green"))
    parser.add_argument("--expect-release", required=True)
    parser.add_argument("--format", required=True, choices=("terraform", "bicep"))
    args = parser.parse_args()
    try:
        route = json.loads(args.route.read_text(encoding="utf-8-sig"))
        result = proposal(route, args.to, args.expect_release, args.format)
    except (ValueError, OSError, http.client.HTTPException) as error:
        sys.exit(str(error))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
