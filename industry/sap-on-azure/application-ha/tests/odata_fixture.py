"""Licensed SAP Gateway contract fixture. Run only within the disposable test network."""

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
import re
import sqlite3
import ssl
from urllib.parse import parse_qs, urlsplit


class Gateway(BaseHTTPRequestHandler):
    def do_GET(self):
        target = urlsplit(self.path)
        query = parse_qs(target.query)
        if target.path == "/sap/public/ping":
            return self.reply(200, {"node": os.environ["NODE"]})
        if self.headers.get("Authorization") != "Bearer disposable-local-token":
            return self.reply(401, {})
        match = re.fullmatch(
            r"/sap/opu/odata/SAP/API_BUSINESS_PARTNER/A_BusinessPartner\(BusinessPartner='([A-Za-z0-9]+)'\)",
            target.path,
        )
        if match and query == {"$select": ["BusinessPartner"], "$format": ["json"]}:
            with sqlite3.connect("file:/work/facts.db?mode=ro", uri=True) as db:
                row = db.execute(
                    "SELECT id FROM partner WHERE id=?", [match[1]]
                ).fetchone()
            if row:
                return self.reply(200, {"d": {"BusinessPartner": row[0]}})
        self.reply(404, {})

    def reply(self, code, obj):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    server = ThreadingHTTPServer(("", 8443), Gateway)
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain("/work/cert.pem", "/work/key.pem")
    server.socket = ctx.wrap_socket(server.socket, server_side=True)
    server.serve_forever()
