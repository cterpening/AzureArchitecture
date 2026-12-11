"""Assert the complete IPv4 answer from one side of a hybrid DNS connection."""
import argparse
import ipaddress

import dns.resolver


def answer(server, port, hostname, expected, tcp=False):
    resolver = dns.resolver.Resolver(configure=False)
    resolver.nameservers = [str(ipaddress.ip_address(server))]
    resolver.port = port
    result = resolver.resolve(hostname.rstrip(".") + ".", "A", tcp=tcp, lifetime=4)
    received = {record.address for record in result}
    wanted = {str(ipaddress.IPv4Address(address)) for address in expected}
    if received != wanted:
        raise ValueError(f"{hostname} returned {sorted(received)}, expected {sorted(wanted)}")
    return sorted(received)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("server")
    parser.add_argument("hostname")
    parser.add_argument("expected", nargs="+")
    parser.add_argument("--port", type=int, default=53)
    parser.add_argument("--tcp", action="store_true")
    args = parser.parse_args()
    print(*answer(args.server, args.port, args.hostname, args.expected, args.tcp))
