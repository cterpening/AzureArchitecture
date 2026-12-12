"""Small application for the isolated Ethernet fault drill."""
import argparse
import hashlib
from http.client import HTTPConnection
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import sys

receipts = {}


class Peer(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def respond(self, status, value):
        body = value.encode()
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_PUT(self):
        payload = self.rfile.read(int(self.headers["Content-Length"]))
        digest = hashlib.sha256(payload).hexdigest()
        if self.path in receipts and receipts[self.path] != digest:
            return self.respond(409, "conflicting receipt")
        receipts[self.path] = digest
        self.respond(200, digest)

    def do_GET(self):
        self.respond(200 if self.path in receipts else 404, receipts.get(self.path, ""))


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--serve", action="store_true")
    p.add_argument("--source")
    p.add_argument("--target")
    p.add_argument("--receipt")
    p.add_argument("--read", action="store_true")
    args = p.parse_args()
    if args.serve:
        ThreadingHTTPServer(("0.0.0.0", 8080), Peer).serve_forever()
    else:
        connection = HTTPConnection(args.target, 8080, timeout=3, source_address=(args.source, 0))
        payload = ("cable continuity " + args.receipt).encode() * 4096
        try:
            connection.request("GET" if args.read else "PUT", "/" + args.receipt, body=None if args.read else payload)
            resp = connection.getresponse()
            digest = resp.read().decode()
        except OSError:
            sys.exit(3)
        finally:
            connection.close()
        if resp.status != 200 or digest != hashlib.sha256(payload).hexdigest():
            sys.exit(4)
        print(digest)
