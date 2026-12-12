"""Private TLS and TCP echo endpoints for the SAP traffic fixture."""

import argparse
import http.server
import socket
import socketserver
import ssl


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        data = self.server.label.encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


class Echo(socketserver.BaseRequestHandler):
    def handle(self):
        self.request.sendall(self.request.recv(128))


def serve(args):
    if args.tls:
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain("/lab/" + args.tls + ".crt", "/lab/" + args.tls + ".key")
        server = http.server.ThreadingHTTPServer(("0.0.0.0", args.port), Handler)
        server.socket = ctx.wrap_socket(server.socket, server_side=True)
        server.label = args.label
    else:
        socketserver.ThreadingTCPServer.allow_reuse_address = True
        server = socketserver.ThreadingTCPServer(("0.0.0.0", args.port), Echo)
    server.serve_forever()


def fetch(args):
    conn = socket.create_connection((args.address, args.port), timeout=2)
    if args.sni:
        ctx = ssl.create_default_context(cafile="/lab/ca.crt")
        conn = ctx.wrap_socket(conn, server_hostname=args.sni)
        conn.sendall(
            f"GET {args.path} HTTP/1.1\r\nHost: {args.sni}\r\nConnection: close\r\n\r\n".encode()
        )
        import http.client

        reply = http.client.HTTPResponse(conn)
        reply.begin()
        print(reply.status, reply.read().decode())
    else:
        conn.sendall(b"SAP transport fixture")
        assert conn.recv(128) == b"SAP transport fixture"
        print("echo")
    conn.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="op", required=True)
    start = sub.add_parser("serve")
    start.add_argument("port", type=int)
    start.add_argument("--tls")
    start.add_argument("--label", default="healthy")
    client = sub.add_parser("fetch")
    client.add_argument("address")
    client.add_argument("port", type=int)
    client.add_argument("--sni")
    client.add_argument("--path", default="/")
    args = parser.parse_args()
    (serve if args.op == "serve" else fetch)(args)
