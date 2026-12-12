"""Execute the real terminal API, SQL procedure and reconciliation against SQL Server Developer."""
from concurrent.futures import ThreadPoolExecutor
from contextlib import ExitStack
from http.server import ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import sys
import threading
import time
from uuid import uuid4

import requests

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from replay import replay
from service import Handler, claims_allowed
from trace import sanitize


def drill():
    node = "zos-oltp-" + uuid4().hex[:8]
    db = "ZosPilot"
    env = dict(os.environ, MSSQL_SA_PASSWORD=secrets.token_urlsafe(32) + "Aa!2")
    def docker(*args, data=None, check=True):
        out = subprocess.run(["docker", *args], env=env, input=data, capture_output=True, encoding="utf-8", errors="replace", timeout=180)
        if check and out.returncode:
            raise RuntimeError(out.stdout.strip() + " " + out.stderr.strip())
        return out
    def sql(query, catalog=db):
        result = docker("exec", "-i", node, "sh", "-c",
                        'SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" exec /opt/mssql-tools18/bin/sqlcmd -S tcp:127.0.0.1,1433 -C -l 3 -U sa -d "$1" -b -r1 -h -1 -W -s "|"',
                        "pilot", catalog, data="SET NOCOUNT ON;\n" + query + "\nGO\n")
        return [line.strip() for line in result.stdout.splitlines() if line.strip() and not line.startswith("Changed database context")]
    with ExitStack() as stack:
        stack.callback(lambda: docker("rm", "-f", "-v", node, check=False))
        docker("run", "-d", "--network", "none", "--name", node, "-e", "ACCEPT_EULA=Y", "-e", "MSSQL_PID=Developer", "-e", "MSSQL_SA_PASSWORD",
               os.environ.get("MSSQL_IMAGE", "mcr.microsoft.com/mssql/server:2022-latest"))
        for attempt in range(80):
            try:
                sql("SELECT 1", "master")
                break
            except RuntimeError:
                if attempt == 79:
                    raise
                time.sleep(1)
        sql("CREATE DATABASE ZosPilot", "master")
        sql((ROOT / "pilot.sql").read_text())
        source = json.loads((ROOT / "sample-source.json").read_text())
        source["units"][0]["unexportedCustomerName"] = "sensitive-source-only"
        trace = sanitize(source, secrets.token_bytes(32))
        assert "sensitive-source-only" not in json.dumps(trace) and "A100" not in json.dumps(trace)
        sql("INSERT dbo.ZosPilotAccount VALUES " + ",".join("('" + k + "'," + str(v) + ")" for k, v in trace["openingBalances"].items()))
        def balances():
            return {s.split("|")[0]: int(s.split("|")[1]) for s in sql("SELECT AccountKey,Balance FROM dbo.ZosPilotAccount")}
        def transfer(fields):
            request, debit, credit, amount, mode = fields
            # Handler has verified all identifiers are fixed-width hexadecimal, amount is an int, and decision is enumerated.
            result = sql(f"EXEC dbo.ZosPilotTransfer '{request}','{debit}','{credit}',{amount},'{mode}'")[0]
            return result.split("|")
        token = secrets.token_urlsafe(32)
        server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        server.authorize = lambda header: header == "Bearer " + token
        server.transfer = transfer
        t = threading.Thread(target=server.serve_forever, daemon=True)
        t.start()
        stack.callback(server.server_close)
        stack.callback(server.shutdown)
        api = "http://127.0.0.1:" + str(server.server_port) + "/transfer"
        def send(event):
            return requests.post(api, headers={"Authorization": "Bearer " + token}, json=event, timeout=60)
        def post(event):
            res = send(event)
            res.raise_for_status()
            return res.json()
        assert requests.post(api, json={}).status_code == 403
        assert send({}).status_code == 400
        assert claims_allowed({"roles": ["ZosPilot.Transfer"]}) and not claims_allowed({"roles": ["Other"]})
        proof = replay(trace, post, balances)
        assert proof == {"units": 4, "uniqueRequests": 4, "accounts": 2, "totalMinorUnits": 12000}
        fields = {k: trace["units"][0][k] for k in ("request","debit","credit","amount","action")}
        last = balances()
        assert post(fields)["terminal"] == "TRANSFER COMPLETE"
        assert send(dict(fields, amount=fields["amount"] + 1)).status_code == 409
        assert balances() == last
        fresh = dict(fields, request=secrets.token_hex(32), amount=50)
        with ThreadPoolExecutor(max_workers=2) as executor:
            p, q = [f.result() for f in [executor.submit(post, fresh), executor.submit(post, fresh)]]
        assert p == q and balances()[fresh["debit"]] == last[fresh["debit"]] - 50
        assert int(sql("SELECT COUNT(*) FROM dbo.ZosPilotReceipt")[0]) == 5
        try:
            replay(trace, post, balances)
        except ValueError as exc:
            assert "opening balances" in str(exc)
        else:
            raise AssertionError("Invalid opening balances accepted")
    print("Real SQL and HTTP verified commit, rollback after debit, refusal, terminal/balance parity, lost response, conflict and concurrent retry.")


if __name__ == "__main__":
    drill()
