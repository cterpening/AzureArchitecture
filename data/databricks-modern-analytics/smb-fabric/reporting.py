"""Check the SQL endpoint's public schema and reconcile channel totals."""
from contextlib import closing
from pathlib import Path


def report(conn, expected):
    with closing(conn.cursor()) as cur:
        cur.execute("SELECT COLUMN_NAME,DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='reporting' "
                    "AND TABLE_NAME='daily_channel_sales' ORDER BY ORDINAL_POSITION")
        schema = list(cur.fetchall())
        if schema != [("business_day","date"), ("channel","varchar"), ("order_count","bigint"), ("net_cents","bigint")]:
            raise ValueError("Fabric reporting table schema differs from the published Delta contract.")
        cur.execute(Path(__file__).with_name("report.sql").read_text())
        rows = [[ch, int(count), int(cents)] for ch,count,cents in cur.fetchall()]
        if rows != expected:
            raise ValueError("Fabric reporting totals differ from independently supplied controls.")
        return rows
