"""Query Spark's unmodified Delta files with an independently implemented transaction-log reader."""
import json
import os
from contextlib import closing
from pathlib import Path
from deltalake import DeltaTable
import duckdb
import pytds
from reporting import report

table = DeltaTable("/publication/daily_channel_sales")
arrow = table.to_pyarrow_dataset()
assert [(f.name, str(f.type)) for f in arrow.schema] == [
    ("business_day","date32[day]"), ("channel","string"), ("order_count","int64"), ("net_cents","int64")]
with duckdb.connect() as sql:
    sql.register("published", arrow)
    sql.execute("CREATE SCHEMA reporting")
    sql.execute("CREATE VIEW reporting.daily_channel_sales AS SELECT * FROM published")
    assert sql.execute("SELECT COUNT(*) FROM published").fetchone() == (4,)
    result = [list(row) for row in sql.execute(Path("report.sql").read_text()).fetchall()]
    assert result == json.loads(Path("expected.json").read_text())
    expected = json.loads(Path("expected.json").read_text())
    with closing(pytds.connect("sql", database="master", user="retail", password=os.environ["FIXTURE_SQL_PASSWORD"])) as conn:
        with closing(conn.cursor()) as cur:
            cur.execute("CREATE SCHEMA reporting")
            cur.execute("CREATE TABLE reporting.daily_channel_sales (business_day DATE, channel VARCHAR(30), order_count BIGINT, net_cents BIGINT)")
            cur.executemany("INSERT INTO reporting.daily_channel_sales VALUES (%s,%s,%s,%s)", sql.execute("SELECT * FROM published").fetchall())
        conn.commit()
        assert report(conn, expected) == result
    print(json.dumps({"deltaVersion":table.version(), "schema":str(arrow.schema), "report":result,
                      "netCents":sum(row[2] for row in result), "tdsVerified":True}))
