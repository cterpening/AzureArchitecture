"""Local Entra and private metadata endpoints for the unmodified Azure-hosted sample."""
import hmac
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
import json
import os
import ssl
import sys
from urllib.parse import parse_qs,urlsplit

IDENTITY=sys.argv[1]=="identity"
ROLES={"https://storage.azure.com/":"BLOB_TOKEN","https://vault.azure.net":"VAULT_TOKEN"}

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        parsed=urlsplit(self.path)
        if IDENTITY:
            audience=parse_qs(parsed.query).get("resource",[""])[0]
            valid=audience in ROLES and hmac.compare_digest(self.headers.get("X-IDENTITY-HEADER",""),os.environ["IDENTITY_HEADER"])
            response={"access_token":os.environ[ROLES[audience]]} if valid else {}
        else:
            role={"safe.blob.core.windows.net":"BLOB_TOKEN","safe.vault.azure.net":"VAULT_TOKEN"}.get(self.headers.get("Host"))
            valid=role is not None and hmac.compare_digest(self.headers.get("Authorization",""),"Bearer "+os.environ[role])
            valid=valid and (parsed.path=="/" and parse_qs(parsed.query).get("comp")==["list"] if role=="BLOB_TOKEN" else parsed.path=="/secrets")
            response={"value":[]}
        self.send_response(200 if valid else 403)
        self.end_headers()
        self.wfile.write(json.dumps(response).encode())
    def log_message(self, *args):
        pass

server=ThreadingHTTPServer(("",8090 if IDENTITY else 8443),Handler)
if not IDENTITY:
    context=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain("/tls/server.crt","/tls/server.key")
    server.socket=context.wrap_socket(server.socket,server_side=True)
server.serve_forever()
