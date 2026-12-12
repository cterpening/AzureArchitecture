"""Exercise the deployed source queries and target T-SQL with a networked TDS database."""
import json
import csv
import os
from pathlib import Path
import re
import sqlite3
import tempfile
from uuid import uuid4

import pytds
from reconcile import reconcile

ACTIVITIES = {a["name"]: a for a in json.loads(Path("activities.json").read_text())}
SQL = Path("azure-sql.sql").read_text()


def target():
    return pytds.connect("store", database="master", user="replica", password=os.environ["FIXTURE_PASSWORD"],
                         autocommit=True, timeout=20)


def tds(statement, params=(), read=False):
    with target() as conn, conn.cursor() as cursor:
        cursor.execute(statement, params)
        return cursor.fetchall() if read else []


def mutate(db, operation, customer, cents=None):
    with db:
        if operation == "D":
            db.execute("DELETE FROM MF.CUSTOMERS WHERE CUSTOMER_ID=?", (customer,))
        elif operation == "U":
            db.execute("UPDATE MF.CUSTOMERS SET CREDIT_CENTS=? WHERE CUSTOMER_ID=?", (cents, customer))
        elif operation == "I":
            db.execute("INSERT INTO MF.CUSTOMERS VALUES (?,?)", (customer, cents))
        else:
            raise ValueError(operation)
        db.execute("UPDATE MF.PUBLISH_CONTROL SET LAST_ID=LAST_ID+1 WHERE STREAM_NAME='CUSTOMER'")
        db.execute("INSERT INTO MF.CUSTOMER_CHANGES SELECT LAST_ID,?,?,? FROM MF.PUBLISH_CONTROL WHERE STREAM_NAME='CUSTOMER'",
                   (operation, customer, cents))


def high(db):
    query = ACTIVITIES["CaptureSource"]["typeProperties"]["source"]["query"]
    return db.execute(query).fetchone()[0]


def low():
    query = ACTIVITIES["ReadCheckpoint"]["typeProperties"]["source"]["sqlReaderQuery"]
    return tds(query, read=True)[0][0]


def rows(db, lower, upper):
    # Bind only the two integer activity results in the deployed ADF concat expression.
    expression = ACTIVITIES["CopyWindow"]["typeProperties"]["source"]["query"]["value"]
    pattern = (r"@concat\('([^']+)',string\(activity\('ReadCheckpoint'\)\.output\.firstRow\.low_mark\),"
               r"'([^']+)',string\(activity\('CaptureSource'\)\.output\.firstRow\.HIGH_MARK\),'([^']+)'\)")
    first, middle, last = re.fullmatch(pattern, expression).groups()
    return db.execute(first + "?" + middle + "?" + last, (lower,upper)).fetchall()


def stage(run, changes):
    # Each ADF Copy retry replaces that run's staged rows before inserting a new attempt.
    tds("DELETE FROM dbo.MfStage WHERE RUN_ID=%s", (run,))
    with target() as conn, conn.cursor() as cursor:
        for seq, op, name, cents in changes:
            cursor.execute("INSERT INTO dbo.MfStage(RUN_ID,CHANGE_ID,OP,CUSTOMER_ID,CREDIT_CENTS) VALUES (%s,%s,%s,%s,%s)",
                           (run,seq,op,name,cents))


def apply(run, lower, upper):
    name = ACTIVITIES["ApplyWindow"]["typeProperties"]["storedProcedureName"]
    assert name == "dbo.MfApply"
    tds("EXEC dbo.MfApply @run_id=%s,@low=%s,@high=%s", (run,lower,upper))


def credits():
    return dict(tds("SELECT customer_id,credit_cents FROM dbo.MfCustomer", read=True))


def rejected(run, lower, upper, message):
    before = (low(), credits())
    try:
        apply(run,lower,upper)
    except pytds.DatabaseError as error:
        assert message in str(error), error
    else:
        raise AssertionError("Invalid window was accepted")
    assert (low(), credits()) == before


def main():
    for batch in re.split(r"(?m)^GO\s*$",SQL):
        if batch.strip():
            tds(batch)
    with tempfile.TemporaryDirectory() as tmp, sqlite3.connect(":memory:") as db:
        db.execute("ATTACH DATABASE ? AS MF", (str(Path(tmp) / "source.db"),))
        db.executescript("""
            CREATE TABLE MF.CUSTOMERS(CUSTOMER_ID TEXT PRIMARY KEY, CREDIT_CENTS INTEGER NOT NULL);
            CREATE TABLE MF.PUBLISH_CONTROL(STREAM_NAME TEXT PRIMARY KEY, LAST_ID INTEGER NOT NULL);
            INSERT INTO MF.PUBLISH_CONTROL VALUES ('CUSTOMER',0);
            CREATE TABLE MF.CUSTOMER_CHANGES(CHANGE_ID INTEGER PRIMARY KEY, OP TEXT, CUSTOMER_ID TEXT, CREDIT_CENTS INTEGER);
        """)
        mutate(db,"I","C01",1000)
        mutate(db,"I","C02",2500)
        first = str(uuid4())
        stage(first,rows(db,0,high(db)))
        apply(first,0,2)
        assert credits() == {"C01":1000,"C02":2500} and low() == 2

        mutate(db,"U","C01",1850)
        mutate(db,"I","C03",900)
        mutate(db,"D","C02")
        lower, upper = low(), high(db)
        assert (lower,upper) == (2,5)
        window = rows(db,lower,upper)
        attempt = str(uuid4())
        stage(attempt,window[:1])
        # The first connection has closed mid-copy. The independent apply sees a partial durable stage.
        rejected(attempt,lower,upper,"Incomplete staged source window")
        stage(attempt,window)
        # Publish another source change after the high watermark has been captured.
        mutate(db,"U","C03",950)
        apply(attempt,lower,upper)
        apply(attempt,lower,upper)  # Lost acknowledgement after SQL commit.
        assert low() == 5 and credits() == {"C01":1850,"C03":900}
        next_run = str(uuid4())
        stage(next_run,rows(db,5,6))
        apply(next_run,5,6)
        source = dict(db.execute("SELECT CUSTOMER_ID,CREDIT_CENTS FROM MF.CUSTOMERS"))
        assert credits() == source == {"C01":1850,"C03":950}
        assert low() == high(db) == 6
        exports = []
        for label, values in (("source",source),("target",credits())):
            path = Path(tmp) / (label + ".csv")
            with path.open("w", newline="", encoding="utf-8") as file:
                writer = csv.writer(file)
                writer.writerow(["CUSTOMER_ID","CREDIT_CENTS"])
                writer.writerows(values.items())
            exports.append(path)
        assert reconcile(*exports,high(db),low())["matched"]
        assert not reconcile(*exports,high(db)+1,low())["matched"]
        exports[1].write_text("CUSTOMER_ID,CREDIT_CENTS\nC01,1851\nC04,949\n")
        diff = reconcile(*exports,high(db),low())
        assert not diff["matched"] and (diff["missing"],diff["extra"],diff["different"]) == (["C03"],["C04"],["C01"])
        assert not tds("SELECT * FROM dbo.MfStage",read=True)

        invalid = str(uuid4())
        stage(invalid,[(7,"U","C01",10),(8,"D","MISSING",None)])
        rejected(invalid,6,8,"Update or delete has no target row")
        rejected(invalid,5,4,"Invalid source window")
        rejected(invalid,1,2,"Stale or missing target checkpoint")
        empty = str(uuid4())
        stage(empty,[])
        apply(empty,6,6)
        assert credits() == source and low() == 6
        print(json.dumps({"sourceFixture": "SQLite", "target": "Babelfish TDS", "watermark": low(),
                          "customerRows": len(source), "creditCents": sum(source.values()),
                          "missingOrExtraRows": 0, "duplicateApplications": 0, "deletedCustomerAbsent": "C02" not in credits()}))


if __name__ == "__main__":
    main()
