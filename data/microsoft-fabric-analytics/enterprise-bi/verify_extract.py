"""Run the AdventureWorksDW extractor on actual TDS tables with currency/date exclusions."""
from contextlib import closing
from datetime import date
import os
from pathlib import Path
import tempfile
import pytds
from extract_sales import extract


with closing(pytds.connect("sql",database="master",user="retail",password=os.environ["FIXTURE_SQL_PASSWORD"])) as conn:
    with closing(conn.cursor()) as cur:
        cur.execute("CREATE TABLE dbo.DimProductCategory(ProductCategoryKey INT, EnglishProductCategoryName VARCHAR(40))")
        cur.execute("CREATE TABLE dbo.DimProductSubcategory(ProductSubcategoryKey INT, ProductCategoryKey INT)")
        cur.execute("CREATE TABLE dbo.DimProduct(ProductKey INT, ProductAlternateKey VARCHAR(40),ProductSubcategoryKey INT)")
        cur.execute("CREATE TABLE dbo.DimCurrency(CurrencyKey INT,CurrencyAlternateKey VARCHAR(3))")
        cur.execute("CREATE TABLE dbo.FactInternetSales(SalesOrderNumber VARCHAR(40),SalesOrderLineNumber INT,ProductKey INT,OrderQuantity INT,UnitPrice DECIMAL(19,4),OrderDateKey INT,CurrencyKey INT)")
        for table, values in (("DimProductCategory","(1,'Tools'),(2,'Hardware')"),("DimProductSubcategory","(1,1),(2,2)"),
                              ("DimProduct","(1,'HAMMER',1),(2,'NAIL',2),(3,'SCREW',2)"),("DimCurrency","(1,'USD'),(2,'EUR')"),
                              ("FactInternetSales","('O100',1,1,2,18,20260101,1),('O100',2,2,10,0.15,20260101,1),('O101',1,1,1,18,20260102,1),('O102',1,3,5,0.40,20260102,1),('LATE',1,1,1,90,20260201,1),('EURO',1,1,1,90,20260101,2)")):
            cur.execute(f"INSERT INTO dbo.{table} VALUES {values}")
        conn.commit()
    with tempfile.TemporaryDirectory() as temp:
        out = Path(temp)/"sales.csv"
        result = extract(conn,date(2026,1,1),date(2026,2,1),"USD",out)
        assert out.read_text().splitlines() == Path("/work/fixture.csv").read_text().splitlines()
        assert result == {"rows":4,"cents":5750,"currency":"USD"}
        try:
            extract(conn,date(2026,1,1),date(2026,2,1),"USD",out)
        except FileExistsError:
            pass
        else:
            raise AssertionError("An existing immutable extract was replaced.")
print("Reconciled 4 source SQL sales lines and 5750 cents and excluded the other currency and date window.")
