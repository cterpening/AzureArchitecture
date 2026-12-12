"""Run the production Flex client, real TLS SQL engines, ONNX model and HTTP predictor locally."""
from contextlib import ExitStack
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import os
import secrets
import ssl
import sys
import tempfile
import threading
import time
from unittest.mock import patch

import requests
from sql_lab import Lab, certificates

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from benchmark import measure
from echo import Flex, provision, task_receipt
from serve import Handler, Predictor, sql
from train import train


def exercise():
    with ExitStack() as stack:
        files = Path(stack.enter_context(tempfile.TemporaryDirectory()))
        certificates(files)
        lab = Lab(files, stack)
        lab.seed()
        spec = json.loads((ROOT / "topology.example.json").read_text())
        spec.update(sourceSqlServer=lab.nodes[0], cloneSqlServer=lab.nodes[1])
        token = secrets.token_urlsafe(24)
        capture = {}
        submits = []

        class FlexAPI(BaseHTTPRequestHandler):
            def log_message(self, *args):
                pass

            def reply(self, status, obj):
                data = json.dumps(obj).encode()
                self.send_response(status)
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)

            def authorized(self):
                if self.headers.get("Authorization") != "Bearer " + token:
                    self.reply(403, {})
                    return False
                return True

            def do_GET(self):
                if not self.authorized():
                    return
                if self.path == "/api/v1/hosts/sql-ops/databases":
                    self.reply(200, [{"id": "5", "name": "Inventory", "vendor": "mssql", "status": "ONLINE", "host_id": "sql-ops"}])
                elif self.path == "/api/v1/hosts/sql-inference/databases":
                    self.reply(200, [])
                elif self.path == "/api/echo/v1/tasks/pilotTask":
                    self.reply(200, capture["task"])
                elif self.path == "/api/echo/v1/db_snapshots":
                    self.reply(200, [capture["snapshot"]])
                elif self.path == "/api/echo/v1/tasks":
                    self.reply(200, [capture["task"]])
                else:
                    self.reply(404, {})

            def do_POST(self):
                if not self.authorized():
                    return
                body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
                ref = self.headers["hs-ref-id"]
                assert body["destinations"] == [{"host_id": "sql-inference", "db_id": "5", "db_name": "pilot_inventory_v1"}]
                assert body["consistency_level"] == "application" and body["target_state"] == "online"
                if self.path.endswith("/__validate"):
                    capture["validated"] = body
                    self.reply(200, {"valid": True, "issues": []})
                elif self.path == "/api/echo/v1/echo_dbs":
                    assert body == capture["validated"] and not submits
                    submits.append(ref)
                    epoch = int(time.time())
                    lab.clone()
                    capture["snapshot"] = {"id": "snap-a", "host_id": "sql-ops", "timestamp": epoch, "consistency_level": "application",
                                           "databases": [{"db_name": "Inventory", "db_id": "5", "is_echo_db": False}]}
                    capture["task"] = {"request_id": "pilotTask", "ref_id": ref, "state": "completed", "error": "",
                                       "command_type": "CreateCloneCommand", "result": {"db_snapshot": {"id": "snap-a"}, "cloned_dbs": [
                                           {"host_id": "sql-inference", "source_host_id": "sql-ops", "source_db_id": 5,
                                            "name": "pilot_inventory_v1", "source_db_name": "Inventory"}]}}
                    self.reply(202, {"request_id": "pilotTask", "state": "running", "ref_id": ref})
                else:
                    self.reply(404, {})

        def server(handler, tls=False):
            srv = ThreadingHTTPServer(("127.0.0.1", 0), handler)
            if tls:
                ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
                ctx.load_cert_chain(files / "server.pem", files / "server.key")
                srv.socket = ctx.wrap_socket(srv.socket, server_side=True)
            threading.Thread(target=srv.serve_forever, daemon=True).start()
            stack.callback(srv.server_close)
            stack.callback(srv.shutdown)
            return srv

        flexserver = server(FlexAPI, tls=True)
        stack.enter_context(patch.dict(os.environ, {"REQUESTS_CA_BUNDLE": lab.ca}))
        flex = Flex(f"https://localhost:{flexserver.server_port}", token)
        journal = files / "echo.sqlite"
        receipt = provision(flex, spec, journal)
        assert provision(flex, spec, journal) == receipt and len(submits) == 1
        # A forged completion pointing at the production host must never issue an online receipt.
        wrong = json.loads(json.dumps(capture["task"]))
        wrong["result"]["cloned_dbs"][0]["host_id"] = spec["sourceHost"]
        try:
            task_receipt(flex, spec, wrong)
        except ValueError:
            pass
        else:
            raise AssertionError("Incorrect clone lineage accepted")

        lab.execute(0, "Inventory", "UPDATE dbo.Inventory SET quantity=120,watermark=2,committed_utc=SYSUTCDATETIME() WHERE sku='A100'")
        history = json.loads((ROOT / "history.example.json").read_text())
        model = files / "stockout.onnx"
        train(model)
        def reader():
            return sql("localhost", lab.ports[1], "pilot_inventory_v1", "pilot_reader", lab.reader, lab.ca)
        score = server(Handler)
        score.predictor = Predictor(receipt, history, model, reader, 300)
        url = f"http://127.0.0.1:{score.server_port}/predict"
        positive = requests.post(url, json={"sku": "A100"}, timeout=15).json()
        negative = requests.post(url, json={"sku": "B200"}, timeout=15).json()
        assert positive["quantity"] == 8 and positive["watermark"] == 1 and positive["stockoutProbability"] > .85
        assert negative["stockoutProbability"] < .15
        with lab.connect(0, "Inventory") as c, c.cursor() as q:
            q.execute("SELECT quantity,watermark FROM dbo.Inventory WHERE sku='A100'")
            assert q.fetchone() == (120, 2)
        metrics = measure(url, "A100", 8, lambda: lab.connect(0, "Inventory"),
                          lambda: lab.connect(1, "pilot_inventory_v1"), receipt)
        assert metrics["source"]["scoringQueries"] == 0 and metrics["clone"]["scoringQueries"] == 8
        assert metrics["clone"]["scoringLogicalReads"] > 0 and metrics["watermarks"] == [1]
        score.predictor = Predictor(receipt, history, model, lambda: lab.connect(1, "pilot_inventory_v1"), 300)
        assert requests.post(url, json={"sku": "A100"}, timeout=15).status_code == 503  # Overprivileged clone login.
        score.predictor = Predictor(receipt, history, model, lambda: lab.connect(0, "Inventory"), 300)
        assert requests.post(url, json={"sku": "A100"}, timeout=15).status_code == 503  # Wrong database/server.
        score.predictor = Predictor(dict(receipt, snapshotUnix=int(time.time()) - 1000), history, model, reader, 30)
        assert requests.post(url, json={"sku": "A100"}, timeout=15).status_code == 503
        print(json.dumps(metrics))
        if os.environ.get("SILK_KIND"):
            from kubernetes_model import check_cluster
            check_cluster(stack, files, ROOT, lab, receipt, history)


if __name__ == "__main__":
    exercise()
