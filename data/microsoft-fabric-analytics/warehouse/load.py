"""Stage a specific ADLS file with Fabric COPY INTO and reconcile the retail star in one transaction."""
import argparse
from contextlib import closing
import json
from pathlib import Path
import re
from uuid import uuid4

HERE = Path(__file__).resolve().parent
FIELDS = "order_no,line_no,sku,category,units,unit_cents"
COLUMNS = ("order_no VARCHAR(40) NOT NULL, line_no INT NOT NULL, sku VARCHAR(40) NOT NULL, "
           "category VARCHAR(80) NOT NULL, units INT NOT NULL, unit_cents BIGINT NOT NULL")


def source_url(contract, filename):
    root = contract["sourceRoot"]
    if not re.fullmatch(r"https://[a-z0-9]{3,24}\.dfs\.core\.windows\.net/warehouse-ingest", root):
        raise ValueError("Expected the deployed warehouse ingestion container.")
    if not re.fullmatch(r"[A-Za-z0-9_-]{1,100}\.csv", filename):
        raise ValueError("Supply a single immutable CSV filename.")
    return root + "/" + filename


def initialize(conn):
    with closing(conn.cursor()) as cur:
        for batch in re.split(r"(?im)^GO\s*$", (HERE / "setup.sql").read_text()):
            if batch.strip():
                batch = batch.strip()
                definition = re.match(r"CREATE (PROCEDURE|VIEW) (dbo\.[A-Za-z]+)", batch)
                if definition:
                    cur.execute("SELECT OBJECT_ID(%s)", (definition[2],))
                    if cur.fetchone()[0] is not None:
                        batch = batch.replace("CREATE ", "ALTER ", 1)
                cur.execute(batch)
        conn.commit()


def load(conn, batch, rows, cents, populate):
    if not re.fullmatch(r"[A-Za-z0-9_-]{1,64}", batch) or rows < 1 or cents < 0:
        raise ValueError("Supply a batch ID, positive row count and nonnegative control total.")
    raw = "dbo.RetailInput_" + uuid4().hex
    with closing(conn.cursor()) as cur:
        cur.execute(f"CREATE TABLE {raw} ({COLUMNS})")
        conn.commit()
        try:
            populate(cur, raw)
            conn.commit()
            # All writers update the same row before touching the shared reconciliation tables.
            # Fabric can abort a contending writer under snapshot isolation. An exact rerun is safe.
            cur.execute("UPDATE dbo.RetailLoadLock SET revision=revision+1 WHERE lock_id=1")
            cur.execute("DELETE FROM dbo.RetailStage")
            cur.execute(f"INSERT INTO dbo.RetailStage ({FIELDS}) SELECT {FIELDS} FROM {raw}")
            cur.execute("EXEC dbo.ReconcileRetailSales %s,%s,%s", (batch, rows, cents))
            cur.execute("DELETE FROM dbo.RetailStage")
            conn.commit()
        except Exception:
            conn.rollback()
            raise
        finally:
            cur.execute(f"DROP TABLE {raw}")
            conn.commit()


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("contract", type=Path)
    cli.add_argument("--database", required=True, help="Warehouse item display name")
    cli.add_argument("--create-warehouse", action="store_true", help="Create a Warehouse item when the name is available")
    cli.add_argument("--initialize", action="store_true", help="Install the tables, procedure and consumption view")
    cli.add_argument("--file", required=True)
    cli.add_argument("--batch", required=True)
    cli.add_argument("--rows", required=True, type=int)
    cli.add_argument("--cents", required=True, type=int)
    args = cli.parse_args()
    contract = json.loads(args.contract.read_text(encoding="utf-8-sig"))
    source = source_url(contract, args.file)
    import certifi
    import pytds
    from azure.identity import AzureCliCredential
    from warehouse_item import Fabric, ensure

    credential = AzureCliCredential()
    endpoint = ensure(contract, args.database, args.create_warehouse, Fabric(credential).request)
    with closing(pytds.connect(endpoint, database=args.database, cafile=certifi.where(),
                               validate_host=True, timeout=300,
                               access_token_callable=lambda: credential.get_token("https://database.windows.net/.default").token)) as conn:
        if args.initialize:
            initialize(conn)
        def copy(cur, table):
            cur.execute(f"COPY INTO {table} FROM '{source}' WITH (FILE_TYPE='CSV', FIRSTROW=2, "
                        "FIELDTERMINATOR=',', ROWTERMINATOR='0x0a', MAXERRORS=0, CREDENTIAL=(IDENTITY='Workspace Identity'))")
        load(conn, args.batch, args.rows, args.cents, copy)
        with closing(conn.cursor()) as cur:
            cur.execute("SELECT category,sale_lines,units,gross_cents FROM dbo.RetailCategorySales ORDER BY category")
            print(json.dumps(cur.fetchall()))


if __name__ == "__main__":
    main()
