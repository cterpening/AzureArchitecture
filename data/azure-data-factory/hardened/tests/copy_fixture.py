"""Run inside the isolated Docker network with the SQL and Blob emulators."""
import ipaddress
import json
import os
from pathlib import Path
import socket
import time

from azure.core.credentials import AzureNamedKeyCredential
from azure.storage.blob import BlobServiceClient
import pytds


def connect_sql():
    for attempt in range(30):
        try:
            return pytds.connect("source", user="sourcefixture", password=os.environ["PRIVATE_TEST_PASSWORD"],
                                 database="master", autocommit=True, login_timeout=3, timeout=20)
        except pytds.Error:
            if attempt == 29:
                raise
            time.sleep(1)


def main():
    # The fixture uses Docker DNS and an internal-only network with no published ports.
    assert all(line.split()[1] != "00000000" for line in Path("/proc/net/route").read_text().splitlines()[1:])
    for host, port in (("source", 1433), ("storage", 10000)):
        assert ipaddress.ip_address(socket.gethostbyname(host)).is_private
        with socket.create_connection((host, port), timeout=5):
            pass
    with connect_sql() as db:
        cur = db.cursor()
        for statement in Path("/test/source.sql").read_text().split("\nGO"):
            if statement.strip():
                cur.execute(statement)
        cur.execute("INSERT dbo.FinanceSourceBatch VALUES ('2026-01-15', 3, 0)")
        cur.execute("""INSERT dbo.FinanceExport VALUES
                    ('2026-01-15',1,1,5,100,'initial'),('2026-01-15',1,2,5,110,'corrected'),
                    ('2026-01-15',2,1,8,-20,NULL)""")
        try:
            cur.execute("EXEC dbo.ReadFinanceBatch '2026-01-15'")
        except pytds.Error:
            pass
        else:
            raise AssertionError("The source accepted an open finance batch")
        cur.execute("UPDATE dbo.FinanceSourceBatch SET IsClosed=1")
        cur.execute("EXEC dbo.ReadFinanceBatch '2026-01-15'")
        columns = [c[0] for c in cur.description]
        rows = [dict(zip(columns, row)) for row in cur.fetchall()]
    credential = AzureNamedKeyCredential("finance", os.environ["PRIVATE_TEST_STORAGE_KEY"])
    with BlobServiceClient("http://storage:10000/finance", credential=credential) as service:
        container = service.create_container("raw")
        blob = container.upload_blob("finance/landing/private-test/rows.json", json.dumps(rows))
        landed = json.loads(blob.download_blob().readall())
    assert len(landed) == 3
    assert sorted((row["TransactionId"], row["Revision"], row["AmountCents"]) for row in landed) == [
        (1, 1, 100), (1, 2, 110), (2, 1, -20)]
    print("Private SQL to Blob fixture passed. Three rows, two transactions and one correction landed.")


if __name__ == "__main__":
    main()
