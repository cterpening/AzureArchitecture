"""Run the public PowerShell document probe against independent HTTP server processes and a durable library."""
from contextlib import closing
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import multiprocessing as mp
from pathlib import Path
import sqlite3
import subprocess
import tempfile
import unittest
from urllib.parse import unquote
from uuid import uuid4


ROOT = Path(__file__).resolve().parents[1]


def serve(database, port, ready):
    class Site(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def send(self, code, data, content_type):
            self.send_response(code)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def reply(self, code, data):
            self.send(code, json.dumps({"d": data}).encode(), "application/json")

        def do_POST(self):
            path = unquote(self.path)
            if path.endswith("/contextinfo"):
                self.reply(200, {"GetContextWebInformation": {"FormDigestValue": "fixture-digest"}})
                return
            if ("/GetFolderByServerRelativeUrl('/sites/pilot/Docs')/Files/add(url='" not in path or
                    not path.endswith("',overwrite=false)") or self.headers.get("X-RequestDigest") != "fixture-digest"):
                self.reply(403, {})
                return
            name = path.split("Files/add(url='")[1].split("'")[0]
            data = self.rfile.read(int(self.headers["Content-Length"]))
            with closing(sqlite3.connect(database)) as conn, conn:
                try:
                    conn.execute("insert into docs values (?,?,?)", ("/sites/pilot/Docs/" + name, str(uuid4()), data))
                except sqlite3.IntegrityError:
                    self.reply(409, {})
                    return
            self.reply(201, {})

        def do_GET(self):
            path = unquote(self.path)
            name = path.split("GetFileByServerRelativeUrl('", 1)[1].split("')", 1)[0]
            with closing(sqlite3.connect(database)) as conn:
                row = conn.execute("select uid, bytes from docs where name=?", (name,)).fetchone()
            if not row:
                self.reply(404, {})
            elif path.endswith("/$value"):
                self.send(200, row[1], "application/octet-stream")
            else:
                self.reply(200, {"UniqueId": row[0], "ServerRelativeUrl": name})

    http = ThreadingHTTPServer(("127.0.0.1", port), Site)
    ready.send(http.server_port)
    http.serve_forever()


class RoundTrip(unittest.TestCase):
    def test_database_failover_contract(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            db = folder / "library.db"
            with closing(sqlite3.connect(db)) as conn, conn:
                conn.execute("create table docs(name text primary key, uid text, bytes blob)")
            receipt, witness = folder / "receipt.json", folder / "witness.json"
            run_id = str(uuid4())

            def start(port):
                rx, tx = mp.Pipe(False)
                server = mp.Process(target=serve, args=(db, port, tx))
                server.start()
                self.addCleanup(lambda: (server.terminate(), server.join()) if server.is_alive() else None)
                self.assertTrue(rx.poll(10))
                return server, rx.recv()

            first, port = start(0)
            site = f"http://127.0.0.1:{port}/sites/pilot"
            observed = dict(site=site, sql_primary="sql-a", farm_id=str(uuid4()), sql_listener="sql.example.test", database="content", database_group_id=str(uuid4()))
            def probe(action):
                witness.write_text(json.dumps(observed), encoding="utf-8")
                return subprocess.run(["pwsh", "-NoProfile", "-File", str(ROOT / "Test-FarmDocument.ps1"), "-Action", action,
                                       "-Site", site, "-Library", "/sites/pilot/Docs", "-RunId", run_id, "-Witness", str(witness),
                                       "-Receipt", str(receipt)], capture_output=True, text=True, timeout=25)
            capture = probe("Capture")
            self.assertEqual(capture.returncode, 0, capture.stderr)
            self.assertIn("primary must have changed", probe("Verify").stderr)
            first.terminate()
            first.join()
            second, _ = start(port)
            observed["sql_primary"] = "sql-b"
            reread = probe("Verify")
            self.assertEqual(reread.returncode, 0, reread.stderr)
            before, after = json.loads(receipt.read_text(encoding="utf-8-sig")), json.loads(reread.stdout)
            self.assertEqual((before["sha256"], before["unique_id"]), (after["sha256"], after["unique_id"]))
            with closing(sqlite3.connect(db)) as conn, conn:
                conn.execute("update docs set bytes=?", (b"wrong",))
            self.assertIn("bytes changed", probe("Verify").stderr)
            second.terminate()
            second.join()
