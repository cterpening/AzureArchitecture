"""Check DNS, TLS and an expected HTTPS response from the provisioned Cloud PC."""
import argparse
import json
import socket
from urllib.parse import urlsplit

import requests


def probe(url, expected, *, ca=True):
    endpoint = urlsplit(url)
    if endpoint.scheme != "https" or not endpoint.hostname or endpoint.username or endpoint.password:
        raise ValueError("Use an HTTPS URL without embedded credentials")
    addresses = sorted({row[4][0] for row in socket.getaddrinfo(endpoint.hostname, endpoint.port or 443,
                                                               type=socket.SOCK_STREAM)})
    result = requests.get(url, timeout=(8, 20), verify=ca, allow_redirects=False, stream=True)
    with result:
        if result.status_code != expected:
            raise RuntimeError(f"{endpoint.hostname}: expected {expected}, received {result.status_code}")
        return {"host": endpoint.hostname, "addresses": addresses, "httpsStatus": result.status_code}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("url", help="A known HTTPS application URL reachable through the target VNet")
    parser.add_argument("--expect", type=int, default=200)
    parser.add_argument("--ca", help="Enterprise certificate authority bundle for a private application")
    args = parser.parse_args()
    print(json.dumps(probe(args.url, args.expect, ca=args.ca or True), indent=2))
