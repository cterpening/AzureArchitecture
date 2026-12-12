"""Small orders API for exercising a recovered web, business and database tier."""

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path

from verify_watermark import connection, verify_watermark


class Orders(BaseHTTPRequestHandler):
    def response(self, status, content):
        payload = json.dumps(content).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def ready(self):
        try:
            watermark = json.loads(Path(os.environ["WATERMARK_FILE"]).read_text())
            verify_watermark(
                watermark["order_id"], watermark["receipt"], watermark["cents"]
            )
        except Exception as error:
            self.log_error("Readiness failed (%s): %s", type(error).__name__, error)
            self.response(503, {"ready": False})
            return False
        return True

    def do_GET(self):
        if not self.ready():
            return
        if self.path == "/ready":
            self.response(200, {"region": os.environ["REGION"], "ready": True})
            return
        if self.path.startswith("/orders/") and self.path[8:].isdecimal():
            try:
                with connection() as conn, conn.cursor() as cursor:
                    cursor.execute(
                        "SELECT receipt,cents FROM dbo.DrOrders WHERE order_id=%s",
                        (int(self.path[8:]),),
                    )
                    row = cursor.fetchone()
            except Exception:
                self.response(503, {"ready": False})
                return
            if row:
                self.response(
                    200,
                    {
                        "region": os.environ["REGION"],
                        "receipt": row[0],
                        "cents": row[1],
                    },
                )
                return
        self.response(404, {})

    def do_POST(self):
        if self.path != "/orders":
            self.response(404, {})
            return
        if not self.ready():
            return
        try:
            size = int(self.headers.get("Content-Length", 0))
            if not 0 < size <= 4096:
                raise ValueError()
            data = json.loads(self.rfile.read(size))
            key, receipt, cents = data["order_id"], data["receipt"], data["cents"]
            if (
                type(key) != int
                or type(cents) != int
                or cents < 0
                or not isinstance(receipt, str)
                or not 1 <= len(receipt) <= 64
            ):
                raise ValueError()
        except (ValueError, KeyError, TypeError):
            self.response(400, {})
            return
        try:
            with connection() as conn, conn.cursor() as cursor:
                cursor.execute(
                    "INSERT INTO dbo.DrOrders(order_id,receipt,cents) VALUES(%s,%s,%s)",
                    (key, receipt, cents),
                )
                conn.commit()
        except Exception as error:
            self.log_error("Order write failed (%s): %s", type(error).__name__, error)
            self.response(503, {"detail": "Check the receipt before retrying"})
            return
        self.response(201, {**data, "region": os.environ["REGION"]})


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 8080), Orders).serve_forever()
