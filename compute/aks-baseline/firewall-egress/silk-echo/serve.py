"""Score inventory from the verified SQL clone and an exported historical demand window."""
from datetime import timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import time

import numpy as np
import onnxruntime as ort
import pytds
import sql_tls


def sql(host, port, db, user, password, ca):
    return sql_tls.connect(server=host, port=port, database=db, user=user, password=password, cafile=ca,
                         readonly=True, appname="silk-clone-inference", login_timeout=8,
                         timeout=8, autocommit=True, disable_connect_retry=True)


class Predictor:
    def __init__(self, receipt, history, model, connect, max_age):
        self.receipt = receipt
        self.history = history
        self.connect = connect
        self.max_age = max_age
        if (not receipt["cloneDb"].startswith("pilot_") or receipt["sourceSqlServer"].casefold() == receipt["cloneSqlServer"].casefold()
                or receipt["sourceHost"].casefold() == receipt["cloneHost"].casefold() or not receipt["snapshotId"]):
            raise ValueError("Invalid clone receipt.")
        opts = ort.SessionOptions()
        opts.intra_op_num_threads = 1
        self.session = ort.InferenceSession(str(model), opts, providers=["CPUExecutionProvider"])

    def predict(self, sku):
        if not isinstance(sku, str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,40}", sku):
            raise ValueError("Invalid SKU.")
        now = time.time()
        age = now - self.receipt["snapshotUnix"]
        if not 0 <= age <= self.max_age:
            raise RuntimeError("Clone exceeds approved freshness window.")
        history = self.history["dailyUnits"].get(sku)
        if not isinstance(history, list) or not history or any(type(n) is not int or n < 0 for n in history):
            raise KeyError(sku)
        with self.connect() as conn, conn.cursor() as cur:
            cur.execute("""SELECT CONVERT(nvarchar(128), SERVERPROPERTY('ServerName')), DB_NAME(),
                                  HAS_PERMS_BY_NAME('dbo.Inventory','OBJECT','UPDATE'),
                                  HAS_PERMS_BY_NAME('dbo.Inventory','OBJECT','INSERT'),
                                  HAS_PERMS_BY_NAME('dbo.Inventory','OBJECT','DELETE')""")
            server, db, *writes = cur.fetchone()
            if (server.casefold() != self.receipt["cloneSqlServer"].casefold() or db != self.receipt["cloneDb"]
                    or writes != [0, 0, 0]):
                raise RuntimeError("Clone target or reader permissions differ.")
            cur.execute("SELECT /*silk-clone-read*/ quantity, watermark, committed_utc FROM dbo.Inventory WHERE sku=%s", (sku,))
            row = cur.fetchone()
            if not row:
                raise KeyError(sku)
        quantity, watermark, committed = row
        data_epoch = committed.replace(tzinfo=timezone.utc).timestamp()
        if data_epoch > self.receipt["snapshotUnix"] + 1:
            raise RuntimeError("Row commit is newer than the captured clone.")
        features = np.array([[quantity / 100, sum(history) / len(history) / 10]], dtype=np.float32)
        risk = float(self.session.run(["probability"], {"features": features})[0][0, 0])
        return {"sku": sku, "quantity": quantity, "watermark": watermark, "stockoutProbability": round(risk, 6),
                "historyVersion": self.history["version"], "snapshotId": self.receipt["snapshotId"],
                "cloneAgeSeconds": round(age, 3), "rowAgeSeconds": round(now - data_epoch, 3)}


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/health":
            self.send_error(404)
            return
        self.send_response(200)
        self.end_headers()

    def do_POST(self):
        if self.path != "/predict":
            self.send_error(404)
            return
        try:
            size = int(self.headers.get("Content-Length", 0))
            if not 0 < size <= 512:
                raise ValueError("Expected a small JSON request.")
            payload = json.loads(self.rfile.read(size))
            if not isinstance(payload, dict):
                raise ValueError("Expected a JSON object.")
            response = json.dumps(self.server.predictor.predict(payload.get("sku"))).encode()
        except (ValueError, KeyError):
            self.send_error(400, "Invalid or unavailable SKU")
            return
        except (RuntimeError, pytds.Error, OSError):
            self.send_error(503, "Verified clone unavailable")
            return
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(response)))
        self.end_headers()
        self.wfile.write(response)


def main():
    assets = Path(os.environ.get("PILOT_CONFIG", "/config"))
    receipt = json.loads((assets / "receipt.json").read_text(encoding="utf-8-sig"))
    history = json.loads((assets / "history.json").read_text(encoding="utf-8-sig"))
    def connect():
        return sql(os.environ["CLONE_SQL_DNS"], 1433, receipt["cloneDb"], os.environ["CLONE_READER"],
                   os.environ["CLONE_PASSWORD"], str(assets / "sql-ca.pem"))
    server = ThreadingHTTPServer(("0.0.0.0", 8080), Handler)
    server.predictor = Predictor(receipt, history, Path(__file__).with_name("stockout.onnx"), connect,
                                 int(os.environ.get("MAX_CLONE_AGE_SECONDS", "900")))
    server.serve_forever()


if __name__ == "__main__":
    main()
