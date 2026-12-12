"""Local private package receiver used only in the traffic fixture."""
from hashlib import sha256
from http.server import BaseHTTPRequestHandler, HTTPServer
import io
import os
from pathlib import Path
from zipfile import ZipFile


class Receiver(BaseHTTPRequestHandler):
    def do_POST(self):
        if self.headers.get("Authorization") != "Bearer " + os.environ["DEPLOY_TOKEN"] or self.path not in ("/web", "/directory"):
            self.send_error(403)
            return
        size = int(self.headers["Content-Length"])
        if size > 80 * 1024 * 1024:
            self.send_error(413)
            return
        data = self.rfile.read(size)
        if sha256(data).hexdigest() != self.headers.get("Package-SHA256"):
            self.send_error(422)
            return
        destination = Path("/apps") / self.path[1:]
        with ZipFile(io.BytesIO(data)) as archive:
            for name in archive.namelist():
                if not (destination / name).resolve().is_relative_to(destination):
                    self.send_error(400)
                    return
            archive.extractall(destination)
        self.send_response(201)
        self.end_headers()


HTTPServer(("0.0.0.0",8080),Receiver).serve_forever()
