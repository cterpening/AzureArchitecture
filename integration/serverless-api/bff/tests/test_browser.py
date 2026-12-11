"""Drive the compiled APIM broker policies with a real Chromium browser and loopback OAuth/HTTPS services."""
import base64
import hashlib
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import ipaddress
import json
from pathlib import Path
import secrets
import ssl
import tempfile
import threading
from urllib.parse import parse_qs, urlencode, urlparse

from cryptography import x509
from cryptography.fernet import Fernet
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import NameOID
from playwright.sync_api import expect, sync_playwright
import requests

from gateway import Gateway


def cert(folder):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    now = datetime.now(timezone.utc)
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "localhost")])
    bundle = (x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(key.public_key()).serial_number(2)
              .not_valid_before(now-timedelta(minutes=1)).not_valid_after(now+timedelta(days=1))
              .add_extension(x509.SubjectAlternativeName([x509.DNSName("localhost"), x509.IPAddress(ipaddress.ip_address("127.0.0.1"))]), False)
              .add_extension(x509.BasicConstraints(ca=True,path_length=None), True).sign(key,hashes.SHA256()))
    crt, pem = folder / "ca.pem", folder / "tls.key"
    crt.write_bytes(bundle.public_bytes(serialization.Encoding.PEM))
    pem.write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))
    return crt, pem


class Service(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def answer(self, status, body="", headers=()):
        self.send_response(status)
        for k, v in headers:
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body.encode())

    def dispatch(self):
        path = urlparse(self.path)
        q = {k: v[0] for k,v in parse_qs(path.query).items()}
        env = self.server.env
        if self.server.role == "gateway":
            op = {"/bff/app":"app", "/bff/app.js":"script", "/bff/auth/login":"login", "/bff/auth/callback":"callback",
                  "/bff/profile":"profile", "/bff/auth/logout":"logout"}.get(path.path)
            if not op:
                return self.answer(404)
            result = env["gateway"].invoke(op, dict(self.headers), q)
            headers = result["headers"]
            if op == "login":
                authority = "https://login.microsoftonline.com/"
                location = dict(headers)["Location"]
                assert location.startswith(authority)
                headers = [(key, env["provider"] + "/" + value[len(authority):] if key == "Location" else value)
                           for key, value in headers]
            return self.answer(result["status"], result.get("body", ""), headers)
        if path.path.endswith("/authorize"):
            assert q["code_challenge_method"] == "S256" and q["response_type"] == "code"
            assert q["client_id"] == "client" and q["redirect_uri"] == env["origin"] + "/bff/auth/callback"
            code = secrets.token_urlsafe(32)
            env["codes"][code] = q["code_challenge"]
            return self.answer(302, headers=[("Location",q["redirect_uri"]+"?"+urlencode({"state":q["state"],"code":code}))])
        if path.path.endswith("/token"):
            form = {k:v[0] for k,v in parse_qs(self.rfile.read(int(self.headers["Content-Length"])).decode()).items()}
            challenge = base64.urlsafe_b64encode(hashlib.sha256(form["code_verifier"].encode()).digest()).rstrip(b"=").decode()
            assert self.command == "POST" and form["client_secret"] == env["secret"] and form["grant_type"] == "authorization_code"
            assert form["redirect_uri"] == env["origin"] + "/bff/auth/callback" and env["codes"].pop(form["code"]) == challenge
            return self.answer(200,json.dumps({"token_type":"Bearer","expires_in":env["ttl"],"access_token":env["token"]}),
                               [("Content-Type","application/json")])
        if path.path == "/upstream":
            assert self.headers["Authorization"] == "Bearer " + env["token"] and not self.headers.get("Cookie")
            env["calls"] += 1
            return self.answer(200,json.dumps({"displayName":"Fixture member"}),[("Content-Type","application/json")])
        self.answer(404)

    do_GET = do_POST = dispatch


def main():
    with tempfile.TemporaryDirectory() as directory:
        folder = Path(directory)
        ca, key = cert(folder)
        tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        tls.load_cert_chain(ca,key)
        servers = [ThreadingHTTPServer(("127.0.0.1",0),Service) for _ in range(2)]
        origin = f"https://localhost:{servers[0].server_port}"
        provider = f"https://127.0.0.1:{servers[1].server_port}"
        raw_key = secrets.token_bytes(32)
        env = {"origin":origin, "secret":secrets.token_urlsafe(24), "token":secrets.token_urlsafe(70), "ttl":120, "codes":{}, "calls":0}
        def send(out):
            target = out["url"].replace("https://login.microsoftonline.com",provider)
            result = requests.request(out["method"],target,headers=dict(out["headers"]),data=out.get("body"),verify=str(ca),timeout=6)
            return {"status":result.status_code,"content":result.text}
        values = {"bff-origin":origin,"bff-upstream":provider+"/upstream","bff-client":"client","bff-tenant":"tenant",
                  "bff-scope":"api://private/profile.read","bff-client-secret":env["secret"],
                  "bff-cookie-key":base64.b64encode(raw_key).decode()}
        gateway = Gateway(folder,values,send)
        env["gateway"] = gateway
        env["provider"] = provider
        threads = []
        for role, server in zip(["gateway","idp"],servers):
            server.role,server.env = role,env
            server.socket = tls.wrap_socket(server.socket,server_side=True)
            thread = threading.Thread(target=server.serve_forever,daemon=True)
            thread.start()
            threads.append(thread)
        try:
            with sync_playwright() as tools:
                browser = tools.chromium.launch()
                ctx = browser.new_context(ignore_https_errors=True)
                page = ctx.new_page()
                ctx.route("**/*", lambda route: route.continue_() if urlparse(route.request.url).hostname
                          in {"localhost", "127.0.0.1"} else route.abort())
                page.goto(origin+"/bff/app")
                assert page.evaluate("fetch('/bff/profile').then(r=>r.status)") == 401
                assert page.evaluate("fetch('/bff/auth/callback?state=x&code=x').then(r=>r.status)") == 400
                page.get_by_role("link",name="Sign in").click()
                expect(page.get_by_role("heading",name="Account profile")).to_be_visible()
                page.get_by_role("button",name="Load profile").click()
                expect(page.locator("#result")).to_contain_text("Fixture member")
                assert env["calls"] == 1
                cookies = ctx.cookies()
                session, = [c for c in cookies if c["name"] == "__Host-bff-session"]
                assert session["httpOnly"] and session["secure"] and session["sameSite"] == "Strict" and session["path"] == "/"
                assert not any(c["name"] == "__Host-bff-flow" for c in cookies)
                clear = json.loads(Fernet(base64.urlsafe_b64encode(raw_key)).decrypt(session["value"].encode()))
                assert clear["token"] == env["token"] and env["token"] not in session["value"]
                assert page.evaluate("({cookie:document.cookie,local:localStorage.length,session:sessionStorage.length})") == {
                    "cookie":"","local":0,"session":0}
                page.get_by_role("button",name="Sign out").click()
                expect(page.locator("#result")).to_have_text("Signed out.")
                assert page.evaluate("fetch('/bff/profile').then(r=>r.status)") == 401
                env["ttl"] = 34
                page.get_by_role("link",name="Sign in").click()
                expect(page.get_by_role("heading",name="Account profile")).to_be_visible()
                repeat = next(c for c in ctx.cookies() if c["name"] == "__Host-bff-session")
                page.wait_for_timeout(4500)
                # Exercise server-side expiry even if a client retains the original encrypted cookie.
                expired = requests.get(origin+"/bff/profile",headers={"Cookie":repeat["name"]+"="+repeat["value"]},verify=str(ca),timeout=6)
                assert expired.status_code == 401 and env["calls"] == 1
                browser.close()
            print("Hosted the APIM expressions over HTTPS, completed PKCE, verified the encrypted HttpOnly cookie, private proxy, logout and server expiry.")
        finally:
            for server in servers:
                server.shutdown()
                server.server_close()
            for thread in threads:
                thread.join()
            gateway.close()


if __name__ == "__main__":
    main()
