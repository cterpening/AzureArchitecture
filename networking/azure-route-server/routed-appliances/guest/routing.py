"""Build FRRouting policy for specific IPv4 BGP peers and explicitly permitted prefixes."""

import ipaddress


def ipv4(value):
    addr = ipaddress.ip_address(value)
    if addr.version != 4:
        raise ValueError("This deployment accepts IPv4 peers only")
    return str(addr)


def prefixes(values):
    if not values:
        raise ValueError("An empty route policy would isolate this peer")
    nets = [ipaddress.IPv4Network(v, strict=True) for v in values]
    if any(p.prefixlen == 0 for p in nets):
        raise ValueError("A default route must not be exchanged by this topology")
    return sorted(set(nets))


def asn(number):
    if (
        isinstance(number, bool)
        or not isinstance(number, int)
        or not 1 <= number <= 4294967294
    ):
        raise ValueError("Invalid ASN")
    return number


def render(config):
    local = asn(config["asn"])
    router = ipv4(config["router_id"])
    lines = [
        "frr defaults traditional",
        "hostname azure-edge",
        "service integrated-vtysh-config",
        "!",
        f"router bgp {local}",
        f" bgp router-id {router}",
        " bgp log-neighbor-changes",
        " no bgp default ipv4-unicast",
    ]
    families = [" address-family ipv4 unicast"]
    rules = []
    for network in config.get("originate", []):
        families.append("  network " + str(prefixes([network])[0]))
    seen = set()
    for index, peer in enumerate(config["neighbors"], start=1):
        address, remote = ipv4(peer["address"]), asn(peer["asn"])
        if address in seen or remote == local:
            raise ValueError("Supply distinct external BGP peers")
        seen.add(address)
        lines.extend(
            [
                f" neighbor {address} remote-as {remote}",
                f" neighbor {address} ebgp-multihop 2",
            ]
        )
        if config.get("lab_timers"):
            lines.append(f" neighbor {address} timers 1 3")
        families.append(f"  neighbor {address} activate")
        if peer.get("replace_peer_asn"):
            families.append(f"  neighbor {address} as-override")
        for direction, key in (("in", "receive"), ("out", "send")):
            name = f"PEER{index}-{direction.upper()}"
            for seq, network in enumerate(prefixes(peer[key]), start=1):
                rules.append(f"ip prefix-list {name} seq {seq*10} permit {network}")
            rules.extend(
                [f"route-map {name} permit 10", f" match ip address prefix-list {name}"]
            )
            if direction == "out" and peer.get("standby", False):
                rules.append(f" set as-path prepend {local} {local} {local}")
            rules.append("!")
            families.append(f"  neighbor {address} route-map {name} {direction}")
    if not seen:
        raise ValueError("At least one neighbor is required")
    return "\n".join(
        lines + families + [" exit-address-family", "exit", "!"] + rules + ["end", ""]
    )


def configuration(profile, router_id, azure_peers):
    neighbors = [
        {
            "address": ip,
            "asn": 65515,
            "replace_peer_asn": True,
            "receive": profile["spoke_prefixes"],
            "send": profile["remote_prefixes"],
            "standby": profile["standby"],
        }
        for ip in azure_peers
    ]
    for tunnel in profile["tunnels"]:
        neighbors.append(
            {
                "address": tunnel["peer_ip"],
                "asn": tunnel["peer_asn"],
                "receive": tunnel["receive"],
                "send": tunnel["send"],
                "standby": profile["standby"],
            }
        )
    return {"asn": profile["asn"], "router_id": router_id, "neighbors": neighbors}
