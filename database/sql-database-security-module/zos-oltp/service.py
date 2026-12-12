"""Online terminal endpoint for the approved transfer transaction."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
import re
import struct
from uuid import UUID

from trace import money


def request_fields(data):
    required = {"request", "debit", "credit", "amount", "action"}
    if set(data) != required or not all(isinstance(data[k], str) and re.fullmatch("[0-9a-f]{64}", data[k]) for k in ("request", "debit", "credit")):
        raise ValueError("Expected pseudonymized account and request identifiers.")
    if data["debit"] == data["credit"] or data["action"] not in {"SYNCPOINT", "BACKOUT"}:
        raise ValueError("Invalid transfer participants or syncpoint decision.")
    money(data["amount"], positive=True)
    return tuple(data[k] for k in ("request", "debit", "credit", "amount", "action"))


def azure_connection(credential, host, database):
    import pyodbc
    if not re.fullmatch(r"[a-z0-9-]+\.database\.windows\.net", host) or not re.fullmatch("[A-Za-z0-9_-]{1,128}", database):
        raise ValueError("Invalid Azure SQL host or database.")
    raw = credential.get_token("https://database.windows.net/.default").token.encode("utf-16-le")
    return pyodbc.connect("DRIVER={ODBC Driver 18 for SQL Server};SERVER=tcp:" + host + ",1433;DATABASE=" + database
                          + ";Encrypt=yes;TrustServerCertificate=no;Connection Timeout=15",
                          attrs_before={1256: struct.pack("<I", len(raw)) + raw}, autocommit=True)


class Handler(BaseHTTPRequestHandler):
    def reply(self, code, body):
        raw = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self):
        self.reply(200 if self.path == "/health" else 404, {"status": "ready" if self.path == "/health" else "unknown"})

    def do_POST(self):
        if self.path != "/transfer":
            return self.reply(404, {})
        if not self.server.authorize(self.headers.get("Authorization", "")):
            return self.reply(403, {"error": "Unauthorized terminal"})
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if not 0 < length <= 2048:
                raise ValueError("Invalid body size")
            fields = request_fields(json.loads(self.rfile.read(length)))
        except (KeyError, ValueError, TypeError):
            return self.reply(400, {"error": "Invalid terminal request"})
        try:
            terminal, debit, credit = self.server.transfer(fields)
        except Exception as exc:
            if "50003" in str(exc):
                return self.reply(409, {"error": "Conflicting request ID"})
            return self.reply(503, {"error": "Transaction unavailable"})
        self.reply(200, {"terminal": terminal, "debitAfter": int(debit), "creditAfter": int(credit)})


def claims_allowed(claims):
    return isinstance(claims.get("roles"), list) and "ZosPilot.Transfer" in claims["roles"]


if __name__ == "__main__":
    import jwt
    from azure.identity import DefaultAzureCredential
    tenant = str(UUID(os.environ["TENANT_ID"]))
    issuer = "https://login.microsoftonline.com/" + tenant + "/v2.0"
    keys = jwt.PyJWKClient("https://login.microsoftonline.com/" + tenant + "/discovery/v2.0/keys")
    audience = os.environ["TERMINAL_AUDIENCE"]
    credential = DefaultAzureCredential()
    server = ThreadingHTTPServer(("0.0.0.0", 8080), Handler)
    def authorize(value):
        if not value.startswith("Bearer "):
            return False
        try:
            token = value[7:]
            key = keys.get_signing_key_from_jwt(token).key
            claims = jwt.decode(token, key, algorithms=["RS256"], audience=audience, issuer=issuer,
                                options={"require": ["exp", "iss", "aud"]})
            return claims.get("tid") == tenant and claims_allowed(claims)
        except jwt.PyJWTError:
            return False
    def transfer(fields):
        cn = azure_connection(credential, os.environ["SQL_HOST"], os.environ["SQL_DATABASE"])
        try:
            return cn.cursor().execute("EXEC dbo.ZosPilotTransfer ?,?,?,?,?", *fields).fetchone()
        finally:
            cn.close()
    server.authorize, server.transfer = authorize, transfer
    server.serve_forever()
