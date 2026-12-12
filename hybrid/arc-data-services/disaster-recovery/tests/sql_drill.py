"""Prove the client contract with two SQL Server engines and a restored full + tail-log chain."""
import json
import os
from pathlib import Path
import secrets
import select
import socket
import socketserver
import subprocess
import tempfile
import threading
import time
import uuid

HERE = Path(__file__).resolve().parents[1]
IMAGE = os.environ.get("ARC_DR_SQL_IMAGE", "mcr.microsoft.com/mssql/server:2022-latest")


class Forward(socketserver.BaseRequestHandler):
    def handle(self):
        try:
            with socket.create_connection(("127.0.0.1", self.server.target), timeout=5) as sql:
                sql.settimeout(None)
                while True:
                    for src in select.select([self.request, sql], [], [], 10)[0]:
                        data = src.recv(65536)
                        if not data:
                            return
                        (sql if src is self.request else self.request).sendall(data)
        except OSError:
            pass


def run():
    drill = uuid.uuid4()
    prefix = "arc-dr-" + drill.hex[:10]
    nodes = [prefix + "-a", prefix + "-b"]
    secret = "Aa1!" + secrets.token_urlsafe(26)
    env = dict(os.environ, MSSQL_SA_PASSWORD=secret, SQLCMDPASSWORD=secret,
               ARC_DR_SQL_USER="sa", ARC_DR_SQL_PASSWORD=secret)

    def cmd(args, *, sql=None, check=True, timeout=90):
        return subprocess.run(args, input=sql, env=env, capture_output=True, encoding="utf-8",
                              errors="replace", timeout=timeout, check=check)

    def sql(node, script, check=True):
        result = cmd(["docker", "exec", "-i", "-e", "SQLCMDPASSWORD", node,
                      "/opt/mssql-tools18/bin/sqlcmd", "-S", "localhost", "-U", "sa",
                      "-C", "-b", "-l", "3"], sql=script + "\nGO\n", check=False)
        if check and result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result

    def port(node):
        return int(cmd(["docker", "port", node, "1433/tcp"]).stdout.strip().rsplit(":", 1)[1])

    def transfer(filename):
        with tempfile.TemporaryDirectory() as tmp:
            local = str(Path(tmp, filename))
            cmd(["docker", "cp", nodes[0] + ":/var/opt/mssql/data/" + filename, local])
            cmd(["docker", "cp", local, nodes[1] + ":/tmp/" + filename])

    with socketserver.ThreadingTCPServer(("127.0.0.1", 0), Forward) as proxy:
        endpoint = f"127.0.0.1,{proxy.server_address[1]}"
        proxy.daemon_threads = True
        threading.Thread(target=proxy.serve_forever, daemon=True).start()

        def probe(phase, expected, success=True):
            result = cmd(["pwsh", "-NoProfile", "-File", str(HERE / "Invoke-ClientProbe.ps1"),
                          "-Phase", phase, "-ClientEndpoint", endpoint, "-ExpectedServer", expected,
                          "-Marker", str(drill), "-TrustLocalTestCertificate"], check=False)
            if success:
                if result.returncode:
                    raise RuntimeError(result.stdout + result.stderr)
                proof = json.loads(result.stdout)
                assert proof["endpoint"] == endpoint and proof["server"] == expected
                return proof["rows"]
            if result.returncode == 0:
                raise RuntimeError("Unexpected acceptance of stale or unavailable writer")

        try:
            for node in nodes:
                cmd(["docker", "create", "--name", node, "--hostname", node,
                     "-p", "127.0.0.1::1433", "-e", "MSSQL_SA_PASSWORD", "-e", "ACCEPT_EULA=Y",
                     "-e", "MSSQL_PID=Developer", "-e", "MSSQL_MEMORY_LIMIT_MB=2304", IMAGE])
                cmd(["docker", "start", node], timeout=240)
            for node in nodes:
                deadline = time.monotonic() + 150
                while sql(node, "SELECT 1", check=False).returncode:
                    if time.monotonic() > deadline:
                        raise RuntimeError("SQL Server readiness timed out: " + node)
                    time.sleep(1)
            proxy.target = port(nodes[0])
            probe("Initialize", nodes[0])
            sql(nodes[0], "ALTER DATABASE ArcDrPilot SET RECOVERY FULL;")
            sql(nodes[0], "BACKUP DATABASE ArcDrPilot TO DISK='/var/opt/mssql/data/base.bak' WITH CHECKSUM;")
            transfer("base.bak")
            sql(nodes[1], "RESTORE DATABASE ArcDrPilot FROM DISK='/tmp/base.bak' WITH NORECOVERY, CHECKSUM;")
            assert probe("Commit", nodes[0]) == 1
            assert probe("Commit", nodes[0]) == 1
            probe("Reconnect", nodes[0], success=False)
            sql(nodes[0], "BACKUP LOG ArcDrPilot TO DISK='/var/opt/mssql/data/tail.trn' WITH NORECOVERY, CHECKSUM;")
            transfer("tail.trn")
            cmd(["docker", "stop", "--time", "15", nodes[0]])
            probe("Reconnect", nodes[1], success=False)
            sql(nodes[1], "RESTORE LOG ArcDrPilot FROM DISK='/tmp/tail.trn' WITH RECOVERY, CHECKSUM;")
            proxy.target = port(nodes[1])
            probe("Reconnect", nodes[0], success=False)
            assert probe("Reconnect", nodes[1]) == 2
            assert probe("Reconnect", nodes[1]) == 2
            print("Two SQL Server engines verified the committed marker, writer change and idempotent writes via one TCP endpoint.")
        finally:
            proxy.shutdown()
            for node in nodes:
                cmd(["docker", "rm", "-f", "-v", node], check=False)


if __name__ == "__main__":
    run()
