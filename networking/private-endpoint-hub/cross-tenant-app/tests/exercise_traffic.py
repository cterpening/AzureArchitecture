"""Exercise split DNS, SNI and HTTPS on loopback with Azure's approval states modeled explicitly."""
from contextlib import ExitStack
import http.client
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import socket
import ssl
import subprocess
import threading

from dnslib import A, CNAME, DNSRecord, QTYPE, RCODE, RR
from dnslib.server import BaseResolver, DNSLogger, DNSServer

ROOT = Path(__file__).resolve().parents[1]


def exercise(work, openssl, node, hostname):
    canonical = hostname.removesuffix(".azurewebsites.net") + ".privatelink.azurewebsites.net"
    ips = {"public": "127.0.0.1", "provider": "127.0.0.2", "consumer": "127.0.0.3"}
    state = {"connection": "Pending", "record": False}
    subprocess.run([openssl, "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1", "-subj", f"/CN={hostname}",
                    "-addext", f"subjectAltName=DNS:{hostname}", "-keyout", str(work / "key.pem"), "-out", str(work / "cert.pem")],
                   check=True, capture_output=True)
    client_tls = ssl.create_default_context(cafile=str(work / "cert.pem"))
    server_tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    server_tls.load_cert_chain(work / "cert.pem", work / "key.pem")
    class Resolver(BaseResolver):
        def __init__(self, role):
            self.role = role
        def resolve(self, request, handler):
            reply = request.reply()
            q = str(request.q.qname).rstrip(".")
            if q == hostname:
                reply.add_answer(RR(q, QTYPE.CNAME, rdata=CNAME(canonical), ttl=30))
            elif q == canonical and (self.role != "consumer" or state["record"]):
                reply.add_answer(RR(q, QTYPE.A, rdata=A(ips[self.role]), ttl=30))
            else:
                reply.header.rcode = RCODE.NXDOMAIN
            return reply

    with ExitStack() as cleanup:
        app = subprocess.Popen([node, str(ROOT.parents[1] / "front-door-waf/regional-private-origins/origin.cjs")],
                               env={**os.environ, "ORIGIN_ROLE": "provider", "DEPLOYMENT_REGION": "eastus2", "PORT": "0", "BIND_HOST": "127.0.0.1"},
                               text=True, stdout=subprocess.PIPE)
        def stop_app():
            app.terminate()
            app.wait(timeout=10)
            app.stdout.close()
        cleanup.callback(stop_app)
        app_port = int(app.stdout.readline().strip().split()[-1])

        class Gate(BaseHTTPRequestHandler):
            def do_GET(self):
                role = self.server.tenant_role
                permitted = role == "provider" or (role == "consumer" and state["connection"] == "Approved")
                if self.headers.get("Host") != hostname or not permitted:
                    self.send_error(403)
                    return
                upstream = http.client.HTTPConnection("127.0.0.1", app_port, timeout=3)
                try:
                    upstream.request("GET", self.path, headers={"Host": hostname})
                    r = upstream.getresponse()
                    self.send_response(r.status)
                    self.end_headers()
                    self.wfile.write(r.read())
                finally:
                    upstream.close()
            def log_message(self, fmt, *args):
                pass

        ports, dns_ports = {}, {}
        for role, address in ips.items():
            gateway = ThreadingHTTPServer((address, 0), Gate)
            gateway.tenant_role = role
            gateway.socket = server_tls.wrap_socket(gateway.socket, server_side=True)
            serving = threading.Thread(target=gateway.serve_forever, daemon=True)
            serving.start()
            cleanup.callback(gateway.server_close)
            cleanup.callback(gateway.shutdown)
            ports[address] = gateway.server_port
            resolver = DNSServer(Resolver(role), address="127.0.0.1", port=0, logger=DNSLogger(log="-request,-reply,-truncated,-error"))
            resolver.start_thread()
            cleanup.callback(resolver.stop)
            dns_ports[role] = resolver.server.server_address[1]

        def lookup(role):
            def query(name):
                req = DNSRecord.question(name, "A")
                return DNSRecord.parse(req.send("127.0.0.1", dns_ports[role], timeout=3))
            cname = query(hostname).rr[0]
            assert cname.rtype == QTYPE.CNAME and str(cname.rdata).rstrip(".") == canonical
            answer = query(canonical)
            return None if answer.header.rcode == RCODE.NXDOMAIN else str(answer.rr[0].rdata)

        def request(ip):
            with socket.create_connection((ip, ports[ip]), timeout=3) as conn:
                with client_tls.wrap_socket(conn, server_hostname=hostname) as tls:
                    tls.sendall(f"GET / HTTP/1.1\r\nHost: {hostname}\r\nConnection: close\r\n\r\n".encode())
                    response = http.client.HTTPResponse(tls)
                    response.begin()
                    return response.status, response.read()

        assert request(lookup("public"))[0] == 403
        status, body = request(lookup("provider"))
        assert status == 200 and json.loads(body)["role"] == "provider"
        assert lookup("consumer") is None and request(ips["consumer"])[0] == 403
        state.update(connection="Approved", record=True)
        assert lookup("consumer") == ips["consumer"] and request(lookup("consumer")) == (status, body)
        assert request(lookup("public"))[0] == 403
        state["connection"] = "Disconnected"
        assert request(lookup("consumer"))[0] == 403 and request(lookup("provider"))[0] == 200
        state["record"] = False
        assert lookup("consumer") is None
        print("Validated independent DNS answers, public denial, pending denial, approved TLS to the app, and revocation with a stale DNS record.")
