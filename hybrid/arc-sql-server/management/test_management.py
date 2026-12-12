"""Check evidence correlation against HTTP fixtures, optionally using a genuine SQL Server engine witness."""
import argparse
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
import threading
import time
from unittest.mock import patch
from urllib.parse import parse_qs, urlparse
from uuid import uuid4

import verify


HERE = Path(__file__).resolve().parent
SCOPE = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/pilot"
MACHINE = SCOPE + "/providers/Microsoft.HybridCompute/machines/SQLPILOT"
ASSIGN = MACHINE + "/providers/Microsoft.Authorization/policyAssignments/arc-sql-health"


def run(*args, env=None):
    return subprocess.run(args, check=True, capture_output=True, text=True, env=env, timeout=70).stdout.strip()


@contextmanager
def sql_witness(image):
    name = "arc-sql-test-" + uuid4().hex[:10]
    env = {**os.environ, "MSSQL_SA_PASSWORD": secrets.token_urlsafe(24) + "!Q2a"}
    run("docker", "run", "-d", "--name", name, "--hostname", "SQLPILOT", "-e", "MSSQL_PID=Developer",
        "-e", "ACCEPT_EULA=Y", "-e", "MSSQL_SA_PASSWORD", "-p", "127.0.0.1::1433", image, env=env)
    try:
        endpoint = run("docker", "port", name, "1433/tcp").splitlines()[0]
        with tempfile.TemporaryDirectory() as folder:
            target = Path(folder) / "witness.json"
            env.update({"WITNESS": str(target), "OBSERVER": str(HERE / "Get-SqlWitness.ps1"),
                        "SQLSERVER": "tcp:127.0.0.1," + endpoint.rsplit(":", 1)[1]})
            command = ("$ErrorActionPreference='Stop'; $cred=[pscredential]::new('sa',"
                       "(ConvertTo-SecureString $env:MSSQL_SA_PASSWORD -AsPlainText -Force));"
                       "& $env:OBSERVER -Server $env:SQLSERVER -SqlCredential $cred -OutputFile $env:WITNESS -TrustTestCertificate")
            deadline = time.monotonic() + 150
            while True:
                try:
                    run("pwsh", "-NoProfile", "-Command", command, env=env)
                    break
                except subprocess.CalledProcessError as err:
                    if time.monotonic() >= deadline:
                        raise RuntimeError("Local SQL witness collection failed: " + err.stderr[-1000:]) from err
                    time.sleep(2)
            yield json.loads(target.read_text(encoding="utf-8-sig"))
    finally:
        subprocess.run(["docker", "rm", "-f", name], check=True, capture_output=True)


class Fixture(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, value, status=200):
        self.send_response(status)
        self.end_headers()
        self.wfile.write(json.dumps(value).encode())

    def dispatch(self):
        assert self.headers["Authorization"] == "Bearer fixture"
        uri = urlparse(self.path)
        query = parse_qs(uri.query)
        state = self.server.state
        if uri.path.endswith("/extensions/" + verify.EXT):
            assert self.command == "GET" and query["api-version"] == [verify.MACHINE]
            return self.reply({"properties": {"publisher": "Microsoft.AzureData", "type": verify.EXT, "provisioningState": "Succeeded",
                               "instanceView": {"typeHandlerVersion": "1.1.42", "status": {"code": state["health"]}}}})
        if uri.path == MACHINE:
            return self.reply({"properties": {"osType": "windows", "status": "Connected", "machineFqdn": "SQLPILOT.corp.test"}})
        if uri.path.endswith("/sqlServerInstances"):
            assert self.command == "GET" and query["api-version"] == [verify.DATA]
            if "page" not in query:
                return self.reply({"value": [], "nextLink": self.server.base + self.path + "&page=2"})
            item = {"id": SCOPE + "/providers/Microsoft.AzureArcData/sqlServerInstances/SQLPILOT",
                    "properties": {"containerResourceId": state["source"], "instanceName": state["instance"], "currentVersion": state["version"],
                                   "edition": "Developer", "status": "Registered", "provisioningState": "Succeeded",
                                   "lastInventoryUploadTime": state["inventoryUtc"]}}
            return self.reply({"value": [item]})
        assert self.command == "POST" and uri.path.endswith("/policyStates/latest/queryResults") and query["api-version"] == [verify.POLICY]
        assert ASSIGN in query["$filter"][0] and MACHINE in query["$filter"][0]
        return self.reply({"value": [{"resourceId": MACHINE, "policyAssignmentId": ASSIGN, "complianceState": state["policy"],
                                     "timestamp": state["policyUtc"]}]})

    do_GET = do_POST = dispatch


def exercise(witness):
    now = datetime.now(timezone.utc)
    server = ThreadingHTTPServer(("127.0.0.1", 0), Fixture)
    server.base = "http://127.0.0.1:" + str(server.server_port)
    state = {"source": MACHINE, "instance": witness["instanceName"], "version": witness["productVersion"], "health": "success",
             "policy": "Compliant", "inventoryUtc": now.isoformat(), "policyUtc": now.isoformat()}
    server.state = state
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        with patch.object(verify, "BASE", server.base):
            arm = verify.Arm("fixture")
            inspect = lambda: verify.inspect(arm, MACHINE, witness, "Compliant", timedelta(hours=36))
            receipt, reason = inspect()
            assert not reason and receipt["version"] == witness["productVersion"] and receipt["policyState"] == "Compliant"
            old = (now - timedelta(days=4)).isoformat()
            failures = {"source": (MACHINE+"-other", "one host-bound"), "instance": ("MISSING", "one host-bound"),
                        "version": ("12.0.0000", "version or edition"), "health": ("error", "health"),
                        "policy": ("NonCompliant", "NonCompliant"), "inventoryUtc": (old, "inventory is stale"),
                        "policyUtc": (old, "No recent policy")}
            for key,(value,expected) in failures.items():
                before, state[key] = state[key], value
                receipt, reason = inspect()
                assert receipt is None and expected in reason, (key, reason)
                state[key] = before
            print(f"SQL Server {witness['productVersion']} {witness['edition']}: matched host, instance, extension and policy; rejected seven invalid receipts.")
    finally:
        server.shutdown()
        server.server_close()
        thread.join()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--developer-image", help="Run a disposable local Microsoft SQL Server Developer container under its developer terms")
    args = parser.parse_args()
    if args.developer_image:
        with sql_witness(args.developer_image) as observed:
            exercise(observed)
    else:
        exercise({"machineName": "SQLPILOT", "instanceName": "MSSQLSERVER", "productVersion": "16.0.1000.6", "edition": "Developer Edition"})
