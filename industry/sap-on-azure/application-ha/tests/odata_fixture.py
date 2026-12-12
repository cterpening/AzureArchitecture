"""Licensed SAP Gateway contract fixture. Run only within the disposable test network."""

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from contextlib import closing
import json
import os
import re
import sqlite3
import ssl
from urllib.parse import parse_qs, urlsplit
from pg8000.native import Connection
from pg8000.exceptions import InterfaceError


class Gateway(BaseHTTPRequestHandler):
    def do_GET(self):
        target = urlsplit(self.path)
        query = parse_qs(target.query)
        if target.path == "/sap/public/ping":
            return self.reply(200, {"node": os.environ["NODE"]})
        if self.headers.get("Authorization") != "Bearer disposable-local-token":
            return self.reply(401, {})
        if target.path == "/sap/opu/odata/sap/ZBW_TRANSACTIONS_SRV/AnnualVolumeSet":
            match = re.fullmatch(
                r"FiscalYear eq '([0-9]{4})'", query.get("$filter", [""])[0]
            )
            if (
                not match
                or query.get("$select") != ["FiscalYear,TransactionCount"]
                or query.get("$format") != ["json"]
            ):
                return self.reply(400, {})
            try:
                with closing(
                    Connection(
                        user="report_reader",
                        password="local-fixture-only",
                        database="postgres",
                        host="bw-db",
                        timeout=3,
                        ssl_context=ssl.create_default_context(cafile="/work/cert.pem"),
                    )
                ) as db:
                    rows = db.run(
                        "SELECT fiscal_year, COUNT(*) FROM sales WHERE fiscal_year=:year GROUP BY fiscal_year",
                        year=match[1],
                    )
            except (OSError, InterfaceError):
                return self.reply(503, {})
            return self.reply(
                200,
                {
                    "d": {
                        "results": [
                            {"FiscalYear": year, "TransactionCount": str(count)}
                            for year, count in rows
                        ]
                    }
                },
            )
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
