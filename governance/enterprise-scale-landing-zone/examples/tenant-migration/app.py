"""App Service canary. Each call reads the configured blob with the site's system identity."""
import base64
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
import re
from urllib.parse import parse_qs, urlencode, urlsplit
from urllib.request import Request, urlopen
from uuid import UUID


def read_url(url, headers):
    with urlopen(Request(url, headers=headers), timeout=12) as response:
        raw = response.read(65537)
        if len(raw) > 65536:
            raise ValueError("Pilot response too large.")
        return raw


def prove(challenge, blob_url, identity_url, identity_header, read=read_url):
    UUID(challenge)
    query = urlencode({"resource": "https://storage.azure.com/", "api-version": "2019-08-01"})
    token = json.loads(read(identity_url + "?" + query, {"X-IDENTITY-HEADER": identity_header}))["access_token"]
    payload = token.split(".")[1]
    claims = json.loads(base64.urlsafe_b64decode(payload + "=" * (-len(payload) % 4)))
    tenant, principal = str(UUID(claims["tid"])), str(UUID(claims["oid"]))
    # Storage authenticates and authorizes the bearer on the read. These claims identify that successful operation.
    raw = read(blob_url, {"Authorization": "Bearer " + token, "x-ms-version": "2023-11-03"})
    data = json.loads(raw)
    values = data["values"]
    if not isinstance(values, list) or not values or any(type(v) is not int for v in values):
        raise ValueError("Expected integer measurements.")
    return {"challenge": challenge, "tenant": tenant, "principal": principal, "sha256": hashlib.sha256(raw).hexdigest(),
            "count": len(values), "sum": sum(values)}


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        uri = urlsplit(self.path)
        challenge = parse_qs(uri.query).get("challenge", [""])[0]
        if uri.path != "/canary" or not re.fullmatch(r"[0-9a-fA-F-]{36}", challenge):
            self.send_error(404)
            return
        try:
            proof = prove(challenge, self.server.blob_url, self.server.identity_url, self.server.identity_header)
            raw = json.dumps(proof).encode()
        except (OSError, ValueError, KeyError, IndexError):
            self.send_error(503, "Pilot data unavailable")
            return
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)


if __name__ == "__main__":
    server = ThreadingHTTPServer(("0.0.0.0", int(os.environ.get("PORT", "8000"))), Handler)
    server.blob_url = os.environ["PILOT_BLOB_URL"]
    server.identity_url = os.environ["IDENTITY_ENDPOINT"]
    server.identity_header = os.environ["IDENTITY_HEADER"]
    server.serve_forever()
