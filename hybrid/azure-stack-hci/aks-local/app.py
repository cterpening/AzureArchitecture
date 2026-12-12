"""Small stateful edge receipt service for the GitOps rollout rehearsal."""
from http.server import BaseHTTPRequestHandler, HTTPServer
import os
import re
import sqlite3

db = sqlite3.connect("/receipts/events.sqlite")
db.execute("CREATE TABLE IF NOT EXISTS receipt (id TEXT PRIMARY KEY, note TEXT NOT NULL)")


class Handler(BaseHTTPRequestHandler):
    def reply(self, status, value):
        payload = value.encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def do_GET(self):
        if self.path == "/release":
            return self.reply(200, os.environ["RELEASE"])
        key = re.fullmatch(r"/receipts/([A-Za-z0-9_-]{1,60})", self.path)
        row = db.execute("SELECT note FROM receipt WHERE id=?", (key[1],)).fetchone() if key else None
        self.reply(200, row[0]) if row else self.reply(404, "missing")

    def do_PUT(self):
        key = re.fullmatch(r"/receipts/([A-Za-z0-9_-]{1,60})", self.path)
        length = self.headers.get("Content-Length", "")
        if not key or not length.isdecimal() or not 0 < int(length) <= 128:
            return self.reply(400, "invalid receipt")
        try:
            note = self.rfile.read(int(length)).decode("utf-8")
        except UnicodeDecodeError:
            return self.reply(400, "invalid text")
        with db:
            db.execute("INSERT OR IGNORE INTO receipt VALUES (?,?)", (key[1], note))
            current, = db.execute("SELECT note FROM receipt WHERE id=?", (key[1],)).fetchone()
        self.reply(200 if current == note else 409, current)


HTTPServer(("", 8080), Handler).serve_forever()
