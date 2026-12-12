"""Configure one approved WireGuard overlay per peer. Secret contents stay outside process arguments."""

import base64
import ipaddress
import re
import subprocess
from urllib.parse import urlparse


def key(value):
    text = value.strip()
    if len(base64.b64decode(text, validate=True)) != 32:
        raise ValueError("Expected a 32-byte WireGuard key")
    return text


def apply(tunnel, secret, run=subprocess.run):
    name = tunnel["name"]
    if not re.fullmatch(r"wg[a-z0-9]{1,11}", name):
        raise ValueError("Invalid tunnel interface name")
    address = ipaddress.IPv4Interface(tunnel["address"])
    peer = ipaddress.IPv4Address(tunnel["peer_ip"])
    if peer not in address.network or peer == address.ip:
        raise ValueError("The peer must be a separate member of the tunnel network")
    port = int(tunnel["listen_port"])
    if not 1 <= port <= 65535:
        raise ValueError("Invalid WireGuard listen port")
    endpoint = tunnel["endpoint"].rsplit(":", 1)
    if (
        len(endpoint) != 2
        or not re.fullmatch(r"[A-Za-z0-9.-]+", endpoint[0])
        or not 1 <= int(endpoint[1]) <= 65535
    ):
        raise ValueError("Supply the peer's underlay hostname or address and UDP port")
    routes = {ipaddress.IPv4Network(v, strict=True) for v in tunnel["receive"]}
    if any(v.prefixlen == 0 for v in routes):
        raise ValueError("Only expected remote prefixes may cross the tunnel")
    routes.add(ipaddress.IPv4Network(str(peer) + "/32"))
    private, public = key(secret), key(tunnel["peer_public_key"])
    if run(
        ["ip", "link", "show", "dev", name], capture_output=True, check=False
    ).returncode:
        run(["ip", "link", "add", name, "type", "wireguard"], check=True)
    run(["ip", "address", "replace", str(address), "dev", name], check=True)
    # syncconf atomically replaces peers when the approved remote key rotates.
    config = (
        f"[Interface]\nPrivateKey = {private}\nListenPort = {port}\n[Peer]\nPublicKey = {public}\nEndpoint = {tunnel['endpoint']}\nAllowedIPs = "
        + ", ".join(str(n) for n in sorted(routes))
        + "\nPersistentKeepalive = 25\n"
    )
    run(["wg", "syncconf", name, "/dev/stdin"], input=config, text=True, check=True)
    run(["ip", "link", "set", "dev", name, "up"], check=True)


def retrieve(secret_uri, credential):
    from azure.keyvault.secrets import SecretClient

    url = urlparse(secret_uri)
    if (
        url.scheme != "https"
        or not url.hostname
        or not url.hostname.endswith(".vault.azure.net")
        or not re.fullmatch(r"/secrets/[A-Za-z0-9-]+", url.path)
    ):
        raise ValueError("Expected a public Azure versionless Key Vault secret URI")
    with SecretClient("https://" + url.hostname, credential) as client:
        return client.get_secret(url.path.rsplit("/", 1)[1]).value
