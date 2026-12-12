import json
import socket
import ssl
import sys
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer

if sys.argv[1]=="serve":
    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            data=json.dumps({"peer":self.client_address[0],"service":sys.argv[2]}).encode()
            self.send_response(200)
            self.send_header("Content-Length",str(len(data)))
            self.end_headers()
            self.wfile.write(data)
        def log_message(self,*args):
            pass
    server=ThreadingHTTPServer(("",int(sys.argv[3])),Handler)
    context=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain("/lab/test.crt","/lab/test.key")
    server.socket=context.wrap_socket(server.socket,server_side=True)
    server.serve_forever()
else:
    src,dst,port=sys.argv[2:]
    ctx=ssl.create_default_context(cafile="/lab/test.crt")
    with socket.create_connection((dst,int(port)),timeout=3,source_address=(src,0)) as stream:
        with ctx.wrap_socket(stream,server_hostname="route.example.test") as tls:
            tls.sendall(b"GET / HTTP/1.0\r\nHost: route.example.test\r\n\r\n")
            payload=tls.makefile("rb").read()
            assert b"200 OK" in payload.split(b"\r\n")[0]
            print(payload.split(b"\r\n\r\n",1)[1].decode())
