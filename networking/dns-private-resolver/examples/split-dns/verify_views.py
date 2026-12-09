"""Verify the same application hostname through two operator-specified recursive DNS servers."""
import argparse
import ipaddress

import dns.exception
import dns.flags
import dns.message
import dns.name
import dns.query
import dns.rcode
import dns.rdatatype


def read_view(server, port, name):
    query = dns.message.make_query(name, dns.rdatatype.A)
    answer, _ = dns.query.udp_with_fallback(query, str(ipaddress.ip_address(server)), port=port, timeout=4)
    if answer.rcode() != dns.rcode.NOERROR:
        raise ValueError(f"{server} returned {dns.rcode.to_text(answer.rcode())} for {name}")
    addresses, aliases = set(), set()
    for rrset in answer.answer:
        if rrset.name != name:
            continue
        if rrset.rdtype == dns.rdatatype.A:
            addresses.update(item.address for item in rrset)
        elif rrset.rdtype == dns.rdatatype.CNAME:
            aliases.update(item.target.canonicalize().to_text() for item in rrset)
    return addresses, aliases


def verify(name, front_door, gateway, public, private, public_port=53, private_port=53):
    hostname = dns.name.from_text(name).canonicalize()
    endpoint = dns.name.from_text(front_door).canonicalize()
    gateway = ipaddress.IPv4Address(gateway)
    if endpoint == dns.name.from_text("azurefd.net") or not endpoint.is_subdomain(dns.name.from_text("azurefd.net")):
        raise ValueError("Expected a commercial Azure Front Door endpoint below azurefd.net")
    blocks = ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")
    if not any(gateway in ipaddress.ip_network(block) for block in blocks):
        raise ValueError("Expected a private RFC 1918 IPv4 address for Application Gateway")
    if read_view(public, public_port, hostname) != (set(), {endpoint.to_text()}):
        raise ValueError(f"The public answer for {hostname} must alias {endpoint}")
    if read_view(private, private_port, hostname) != ({str(gateway)}, set()):
        raise ValueError(f"The private answer for {hostname} must contain only {gateway}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("name", "front-door", "gateway", "public-resolver", "private-resolver"):
        parser.add_argument("--" + name, required=True)
    args = parser.parse_args()
    try:
        verify(args.name, args.front_door, args.gateway, args.public_resolver, args.private_resolver)
    except (ValueError, OSError, dns.exception.DNSException) as error:
        parser.exit(1, f"{error}\n")
    print("Both DNS views returned the expected application route.")


if __name__ == "__main__":
    main()
