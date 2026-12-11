"""Extract a single-currency AdventureWorksDW order-date slice for the governed ADLS landing container."""
import argparse
from contextlib import closing
import csv
from datetime import date
import os
from pathlib import Path
import tempfile


QUERY = """
WITH sales AS (
    SELECT f.SalesOrderNumber AS order_no, f.SalesOrderLineNumber AS line_no,
           p.ProductAlternateKey AS sku, c.EnglishProductCategoryName AS category,
           CAST(f.OrderQuantity AS INT) AS units, CAST(ROUND(f.UnitPrice*100,0) AS BIGINT) AS unit_cents
    FROM dbo.FactInternetSales f
    LEFT JOIN dbo.DimProduct p ON p.ProductKey=f.ProductKey
    LEFT JOIN dbo.DimProductSubcategory s ON s.ProductSubcategoryKey=p.ProductSubcategoryKey
    LEFT JOIN dbo.DimProductCategory c ON c.ProductCategoryKey=s.ProductCategoryKey
    JOIN dbo.DimCurrency m ON m.CurrencyKey=f.CurrencyKey
    WHERE f.OrderDateKey >= %s AND f.OrderDateKey < %s AND m.CurrencyAlternateKey=%s
)
SELECT order_no,line_no,sku,category,units,unit_cents,COUNT_BIG(*) OVER () AS source_rows,
       SUM(CAST(units AS BIGINT)*unit_cents) OVER () AS source_cents
FROM sales ORDER BY order_no,line_no
"""


def extract(conn, start, end, currency, output):
    if end <= start or len(currency) != 3 or not currency.isascii() or not currency.isalpha() or not currency.isupper():
        raise ValueError("Supply an ordered half-open date range and a three-letter currency.")
    count = cents = 0
    controls = None
    output = Path(output)
    if output.exists():
        raise FileExistsError(output)
    with tempfile.NamedTemporaryFile(mode="w", dir=output.parent, encoding="utf-8", newline="", delete=False) as staging:
        stage = Path(staging.name)
        try:
            writer = csv.writer(staging, lineterminator="\n")
            writer.writerow(["order_no","line_no","sku","category","units","unit_cents"])
            with closing(conn.cursor()) as cur:
                cur.execute(QUERY, (int(start.strftime("%Y%m%d")),int(end.strftime("%Y%m%d")),currency))
                for row in cur:
                    if any(value is None for value in row[:6]):
                        raise ValueError("A source sale is missing a product dimension or required field.")
                    writer.writerow(row[:6])
                    count += 1
                    cents += int(row[4])*int(row[5])
                    controls = tuple(row[6:])
            if controls != (count,cents):
                raise ValueError("No source rows or the independent query controls differ from the file.")
            staging.close()
            os.link(stage, output)
        finally:
            staging.close()
            stage.unlink(missing_ok=True)
    return {"rows":count,"cents":cents,"currency":currency}


if __name__ == "__main__":
    import certifi
    import json
    import pytds
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--server", required=True)
    cli.add_argument("--database", default="AdventureWorksDW")
    cli.add_argument("--username", required=True)
    cli.add_argument("--ca-file", default=certifi.where(), help="Trusted CA bundle for the source SQL certificate")
    cli.add_argument("--start", required=True, type=date.fromisoformat)
    cli.add_argument("--end", required=True, type=date.fromisoformat)
    cli.add_argument("--currency", required=True)
    cli.add_argument("--output", required=True, type=Path)
    args = cli.parse_args()
    with closing(pytds.connect(args.server,database=args.database,user=args.username,password=os.environ["SOURCE_SQL_PASSWORD"],
                               cafile=args.ca_file,validate_host=True,timeout=90)) as conn:
        print(json.dumps(extract(conn,args.start,args.end,args.currency,args.output)))
