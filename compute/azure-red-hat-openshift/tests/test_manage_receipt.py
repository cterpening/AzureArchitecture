"""Run the HTTP client against two independent local OSLC fixtures backed by SQLite backup/restore."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from contextlib import closing
import json
from pathlib import Path
import re
import sqlite3
import sys
import tempfile
from threading import Thread
import unittest
from urllib.parse import parse_qs, urlsplit
from urllib.request import build_opener, Request
from urllib.error import HTTPError

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "maximo"))
from manage_receipt import Manage, capture, verify


class Fixture(unittest.TestCase):
    def serve(self, path, name, key="scoped-test-key"):
        class API(BaseHTTPRequestHandler):
            def log_message(self, *args):
                pass
            def dispatch(self):
                parsed = urlsplit(self.path)
                if parsed.path != "/maximo/api/os/mxapiasset":
                    return self.send_error(404)
                if self.headers.get("apikey") != key:
                    return self.send_error(403)
                params = parse_qs(parsed.query)
                assert params["lean"] == ["1"]
                with closing(sqlite3.connect(path)) as db, db:
                    db.row_factory = sqlite3.Row
                    if self.command == "POST":
                        obj = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
                        db.execute("INSERT INTO asset(siteid,assetnum,description,status) VALUES(?,?,?,'OPERATING')",
                                   (obj["siteid"], obj["assetnum"], obj["description"]))
                        self.send_response(201)
                        self.end_headers()
                        return
                    where = re.fullmatch(r'siteid="([^"]+)" and assetnum="([^"]+)"', params["oslc.where"][0])
                    assert params["oslc.select"] == ["siteid,assetnum,assetuid,description,status"] and params["oslc.pageSize"] == ["2"]
                    rows = db.execute("SELECT * FROM asset WHERE siteid=? AND assetnum=? LIMIT 2", where.groups())
                    body = json.dumps({"member": [dict(row) for row in rows]}).encode()
                    self.send_response(200)
                    self.send_header("Content-Length", str(len(body)))
                    self.end_headers()
                    self.wfile.write(body)
            do_POST = dispatch
            do_GET = dispatch
        server = ThreadingHTTPServer(("127.0.0.1", 0), API)
        Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        class LocalTransport:
            def open(self, request, timeout):
                path = urlsplit(request.full_url)
                local = Request(f"http://127.0.0.1:{server.server_port}{path.path}?{path.query}", method=request.method,
                                headers=dict(request.header_items()), data=request.data)
                return build_opener().open(local, timeout=timeout)
        return Manage(f"https://{name}.example.invalid", key, LocalTransport())

    def test_distinct_restored_workspace_and_conflict(self):
        with tempfile.TemporaryDirectory() as folder:
            source, restored = (Path(folder) / (n + ".db") for n in ("source", "restored"))
            schema = "CREATE TABLE asset(assetuid INTEGER PRIMARY KEY, siteid TEXT, assetnum TEXT, description TEXT, status TEXT, UNIQUE(siteid,assetnum))"
            for f in (source, restored):
                with closing(sqlite3.connect(f)) as conn, conn:
                    conn.execute(schema)
            a, b = self.serve(source, "source"), self.serve(restored, "restored")
            evidence = capture(a, "TEST", "QA001", "chg-100")
            self.assertEqual(capture(a, "TEST", "QA001", "chg-100")["sha256"], evidence["sha256"])
            with self.assertRaisesRegex(ValueError, "belongs to another"):
                capture(a, "TEST", "QA001", "unrelated")
            with self.assertRaisesRegex(ValueError, "independently"):
                verify(a, evidence)
            with self.assertRaisesRegex(ValueError, "differs"):
                verify(b, evidence)
            with closing(sqlite3.connect(source)) as s, closing(sqlite3.connect(restored)) as t:
                s.backup(t)
            self.assertEqual(verify(b, evidence)["sha256"], evidence["sha256"])
            b.key = "unassigned"
            with self.assertRaises(HTTPError) as denied:
                verify(b, evidence)
            self.assertEqual(denied.exception.code, 403)
            b.key = "scoped-test-key"
            with closing(sqlite3.connect(restored)) as t, t:
                t.execute("UPDATE asset SET status='INACTIVE'")
            with self.assertRaisesRegex(ValueError, "differs"):
                verify(b, evidence)


if __name__ == "__main__":
    unittest.main()
