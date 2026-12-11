"""Read staged CSV records and exercise the deployed T-SQL procedure over TDS on Babelfish."""
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
import csv
import os
from pathlib import Path
import pytds
from load import FIELDS, initialize, load, source_url

HERE = Path(__file__).resolve().parent


def db():
    return pytds.connect("sql", database="master", user="retail", password=os.environ["FIXTURE_SQL_PASSWORD"], login_timeout=30, timeout=60)


def run(batch, rows, cents, expected=None):
    def stage(cur, table):
        cur.executemany(f"INSERT INTO {table}({FIELDS}) VALUES (%s,%s,%s,%s,%s,%s)", rows)
    with closing(db()) as conn:
        try:
            load(conn, batch, len(rows), cents, stage)
        except pytds.DatabaseError as exc:
            if expected and expected.lower() in str(exc).lower():
                return
            raise
        if expected:
            raise AssertionError("Expected rejection: " + expected)


def facts():
    with closing(db()) as conn, closing(conn.cursor()) as cur:
        cur.execute("SELECT category,sale_lines,units,gross_cents FROM dbo.RetailCategorySales ORDER BY category")
        aggregates = cur.fetchall()
        cur.execute("SELECT (SELECT COUNT(*) FROM dbo.RetailBatch),(SELECT COUNT(*) FROM dbo.RetailProduct),(SELECT COUNT(*) FROM dbo.RetailSale),(SELECT COUNT(*) FROM dbo.RetailStage)")
        return aggregates, cur.fetchone()


def verify():
    with closing(db()) as conn:
        initialize(conn)
        initialize(conn)
    with (HERE / "sales-001.csv").open(newline="") as handle:
        reader = csv.reader(handle)
        assert next(reader) == FIELDS.split(",")
        rows = [(a,int(b),c,d,int(e),int(f)) for a,b,c,d,e,f in reader]
    assert source_url({"sourceRoot":"https://retaildemo.dfs.core.windows.net/warehouse-ingest"}, "sales-001.csv").endswith("/warehouse-ingest/sales-001.csv")
    run("daily001", rows, 5750)
    with ThreadPoolExecutor(2) as pool:
        list(pool.map(lambda _: run("daily001", list(reversed(rows)), 5750), range(2)))
    assert facts() == ([("Hardware",2,15,350),("Tools",2,3,5400)], (1,3,4,0))
    run("other", rows, 5750, "already published")
    run("daily001", [(a+"X",b,c,d,e,f) for a,b,c,d,e,f in rows], 5750, "different sales")
    run("bad", rows, 5749, "control mismatch")
    run("bad", [rows[0],rows[0]], 7200, "Duplicate order line")
    run("bad", [("O200",1,"HAMMER","Other",1,100)], 100, "Inconsistent product category")
    run("daily002", [("O200",1,"WRENCH","Tools",1,100)], 100)
    assert facts() == ([("Hardware",2,15,350),("Tools",3,4,5500)], (2,4,5,0))
    print("Reconciled 2 batches, 4 products, 5 facts and 5850 cents after concurrent replay and 5 atomic rejections.")


if __name__ == "__main__":
    verify()
