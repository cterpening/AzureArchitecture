"""Run a synthetic double-entry reconciliation service. Monetary values are integer minor units."""
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json


def reconcile(entries):
    if not isinstance(entries, list) or not 2 <= len(entries) <= 100:
        raise ValueError("Supply between 2 and 100 entries.")
    if any(not isinstance(x, dict) or not isinstance(x.get("account"), str) or not x["account"] or
           type(x.get("minor_units")) is not int or x["minor_units"] == 0 for x in entries):
        raise ValueError("Every entry needs an account and a signed integer amount.")
    if sum(x["minor_units"] for x in entries) != 0:
        raise ValueError("The accounting entries must balance.")
    ordered = sorted((x["account"], x["minor_units"]) for x in entries)
    return {"entries": len(entries), "credit_minor_units": sum(max(0, v) for _, v in ordered),
            "sha256": hashlib.sha256(json.dumps(ordered, separators=(",", ":")).encode()).hexdigest()}


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        if self.path != "/reconcile":
            return self.send_error(404)
        try:
            size = int(self.headers.get("Content-Length", "0"))
            if not 0 < size <= 32768:
                return self.send_error(413)
            result = reconcile(json.loads(self.rfile.read(size)))
            status = 200
        except (UnicodeError, ValueError) as exc:
            result, status = {"error": str(exc)}, 422
        payload = json.dumps(result).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
