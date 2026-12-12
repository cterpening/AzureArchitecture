"""Verify SQL Server's TDE rotation and restore with nonproduction certificates on two disposable engines."""
import argparse
import json
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
import time
from uuid import uuid4

IMAGE = "mcr.microsoft.com/mssql/server@sha256:aa8b3d8c1fcfbc2613c30c9f47df4cdb83cca7d1af3793809be23d9268dc8aff"
DATA = "/var/opt/mssql/data"


def exercise(image):
    prefix = "tde-" + uuid4().hex[:12]
    primary, replica = prefix + "-primary", prefix + "-restore"
    password = "Tde-Proof-9!" + secrets.token_urlsafe(20)
    transfer = "Copy-Key-8!" + secrets.token_urlsafe(16)
    env = dict(os.environ, MSSQL_SA_PASSWORD=password, SQLCMDPASSWORD=password)
    started = []
    network = prefix + "-isolated"

    def docker(*args, sql=None, check=True):
        p = subprocess.run(["docker", *args], input=sql, capture_output=True, text=True, env=env, timeout=180)
        if check and p.returncode:
            raise RuntimeError((p.stdout + p.stderr).replace(password, "[redacted]").replace(transfer, "[redacted]"))
        return p

    def query(host, statement, check=True):
        return docker("exec", "-i", "-e", "SQLCMDPASSWORD", host, "/opt/mssql-tools18/bin/sqlcmd",
                      "-S", "tcp:127.0.0.1,1433", "-U", "sa", "-C", "-b", "-W", "-h", "-1", "-l", "4", "-i", "/dev/stdin",
                      sql="SET NOCOUNT ON;\n" + statement + "\nGO\n", check=check)

    def until(host, statement, expected, seconds=100):
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            p = query(host, statement, False)
            if p.returncode == 0 and p.stdout.strip() == expected:
                return
            time.sleep(1)
        detail = (p.stdout + p.stderr).strip()[-400:]
        raise TimeoutError(f"SQL Server did not reach expected state {expected}. Last response: {detail}")

    def receipt(host, db):
        select = f"""SELECT CONCAT(COUNT_BIG(*), '|', SUM(amount), '|', CONVERT(varchar(64), HASHBYTES('SHA2_256',
       STRING_AGG(CONVERT(varchar(max),CONCAT(id, ':',amount)), ',') WITHIN GROUP(ORDER BY id)),2)) FROM [{db}].dbo.ledger;"""
        return query(host, select).stdout.strip()

    def key_copy(version):
        return (f"BACKUP CERTIFICATE Protector{version} TO FILE='{DATA}/v{version}.cer' "
                f"WITH PRIVATE KEY (FILE='{DATA}/v{version}.pvk', ENCRYPTION BY PASSWORD='{transfer}');")

    def import_key(version):
        query(replica, f"CREATE CERTIFICATE Protector{version} FROM FILE='/tmp/v{version}.cer' "
                       f"WITH PRIVATE KEY (FILE='/tmp/v{version}.pvk', DECRYPTION BY PASSWORD='{transfer}');")

    marker = str(uuid4())
    live_probe = (Path(__file__).resolve().parents[1] / "live_receipt.sql").read_text(encoding="utf-8")
    def check_marker(host, db, mode):
        sql = live_probe.replace("$(ReceiptId)", marker).replace("$(Mode)", mode)
        response = query(host, f"USE [{db}];\nGO\n" + sql)
        if marker not in response.stdout.lower():
            raise AssertionError("The encrypted witness row could not be read.")

    def restore(version, db, check=True):
        return query(replica, f"RESTORE DATABASE [{db}] FROM DISK='/tmp/v{version}.bak' WITH "
                     f"MOVE 'TdeProof' TO '{DATA}/{db}.mdf', MOVE 'TdeProof_log' TO '{DATA}/{db}_log.ldf';", check)

    def send(hostdir, name):
        local = str(hostdir / name)
        docker("cp", f"{primary}:{DATA}/{name}", local)
        docker("cp", local, f"{replica}:/tmp/{name}")
        docker("exec", "-u", "0", replica, "chown", "mssql", "/tmp/" + name)

    try:
        docker("network", "create", "--internal", network)
        for host in (primary, replica):
            docker("run", "--detach", "--rm", "--network", network, "--name", host, "-e", "ACCEPT_EULA=Y",
                   "-e", "MSSQL_PID=Developer", "-e", "MSSQL_SA_PASSWORD", "-e", "MSSQL_MEMORY_LIMIT_MB=2048", image)
            started.append(host)
        for host in started:
            until(host, "SELECT 1;", "1")
            query(host, f"CREATE MASTER KEY ENCRYPTION BY PASSWORD='{transfer}';")

        query(primary, "CREATE CERTIFICATE Protector1 WITH SUBJECT='Initial TDE proof protector';")
        query(primary, "CREATE DATABASE TdeProof;")
        query(primary, """USE TdeProof;
CREATE DATABASE ENCRYPTION KEY WITH ALGORITHM=AES_256 ENCRYPTION BY SERVER CERTIFICATE Protector1;
ALTER DATABASE TdeProof SET ENCRYPTION ON;""")
        encrypted = "SELECT CONVERT(int,encryption_state) FROM sys.dm_database_encryption_keys WHERE database_id=DB_ID('TdeProof');"
        until(primary, encrypted, "3")
        check_marker(primary, "TdeProof", "write")
        query(primary, "USE TdeProof; CREATE TABLE dbo.ledger(id int PRIMARY KEY, amount int NOT NULL); "
                       "INSERT dbo.ledger VALUES(1,125),(2,75);")
        before = receipt(primary, "TdeProof")
        query(primary, f"BACKUP DATABASE TdeProof TO DISK='{DATA}/v1.bak' WITH CHECKSUM;")
        query(primary, key_copy(1))
        query(primary, "CREATE CERTIFICATE Protector2 WITH SUBJECT='Rotated TDE proof protector';")
        query(primary, "USE TdeProof; ALTER DATABASE ENCRYPTION KEY ENCRYPTION BY SERVER CERTIFICATE Protector2;")
        until(primary, encrypted, "3")
        thumbprint = ("SELECT COUNT(*) FROM sys.dm_database_encryption_keys d JOIN master.sys.certificates c ON "
                      "c.thumbprint=d.encryptor_thumbprint WHERE d.database_id=DB_ID('TdeProof') AND c.name='Protector2';")
        until(primary, thumbprint, "1")
        check_marker(primary, "TdeProof", "read")
        if receipt(primary, "TdeProof") != before:
            raise AssertionError("The pre-rotation rows changed.")
        query(primary, "USE TdeProof; INSERT dbo.ledger VALUES(3,80);")
        after = receipt(primary, "TdeProof")
        query(primary, f"BACKUP DATABASE TdeProof TO DISK='{DATA}/v2.bak' WITH CHECKSUM;")
        query(primary, key_copy(2))
        receipts = []
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            for version, expected in [(1, before), (2, after)]:
                for suffix in ["bak", "cer", "pvk"]:
                    send(folder, f"v{version}.{suffix}")
                db = f"Recovered{version}"
                missing = restore(version, db, False)
                if missing.returncode == 0 or "33111" not in missing.stdout + missing.stderr:
                    raise AssertionError("The restore must reject a missing TDE protector certificate.")
                import_key(version)
                restore(version, db)
                check_marker(replica, db, "read")
                actual = receipt(replica, db)
                if actual != expected:
                    raise AssertionError("The independent restore failed the count, sum or ordered hash.")
                receipts.append(actual)
        print(json.dumps({"primary_before_rotation": before, "primary_after_rotation": after,
                          "independent_restores": receipts, "missing_protector_denials": 2}, indent=2))
    finally:
        for host in reversed(started):
            docker("rm", "--force", host, check=False)
        docker("network", "rm", network, check=False)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--accept-sql-eula", action="store_true", required=True, help="Accept the SQL Server Developer EULA for this test")
    parser.add_argument("--image", default=IMAGE)
    args = parser.parse_args()
    exercise(args.image)
