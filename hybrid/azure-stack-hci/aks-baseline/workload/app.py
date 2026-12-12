"""Return a storage-backed installation ID through two independently routable application replicas."""
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
import json
import os
from pathlib import Path
from urllib.request import urlopen
import uuid

role=os.environ["ROLE"]
if role=="store":
    data=Path("/data/installation-id")
    if not data.exists():
        temp=data.with_suffix(".tmp")
        temp.write_text(str(uuid.uuid4()))
        temp.replace(data)

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path=="/ready":
            status,body=200,{"ready":True}
        elif role=="store" and self.path=="/id":
            status,body=200,{"id":data.read_text()}
        elif role=="web" and self.path=="/":
            try:
                with urlopen("http://store:8080/id",timeout=3) as result:
                    body={"id":json.load(result)["id"],"replica":os.environ["HOSTNAME"]}
                status=200
            except OSError:
                status,body=503,{"error":"Store unavailable"}
        else:
            status,body=404,{"error":"Unknown path"}
        encoded=json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type","application/json")
        self.send_header("Content-Length",str(len(encoded)))
        self.end_headers()
        self.wfile.write(encoded)

ThreadingHTTPServer(("",8080),Handler).serve_forever()
