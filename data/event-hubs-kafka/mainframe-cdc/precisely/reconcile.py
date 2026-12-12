"""Compare independent Db2 queries and ordered durable source-event receipts."""
import argparse
from contextlib import closing
import json
import os
from pathlib import Path
import sqlite3
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from precisely.message import transaction
from store import semantic_digest


def read_source(connection):
    cursor = connection.cursor()
    try:
        cursor.execute("SELECT UOW_ID,SEQ_NO,CHANGE_BODY FROM ZPILOT.CDC_OUTBOX ORDER BY SEQ_NO")
        units = [dict(zip(("UOW_ID", "SEQ_NO", "CHANGE_BODY"), row)) for row in cursor.fetchall()]
        cursor.execute("SELECT ACCOUNT_ID,CENTS FROM ZPILOT.PRECISE_ACCT ORDER BY ACCOUNT_ID")
        balances = dict(cursor.fetchall())
        return units, balances
    finally:
        cursor.close()


def reconcile(source, file, expected_binding):
    units, balances = read_source(source)
    expected = []
    for row in units:
        event, sequence, operations = transaction(row)
        expected.append((event, semantic_digest(sequence, operations)))
    if [(row["UOW_ID"], row["SEQ_NO"]) for row in units] != [
        ("OPEN", 1), ("TRANSFER", 2), ("NEW", 4), ("CLOSE", 5)
    ] or balances != {"A": 900, "B": 2100}:
        raise ValueError("The disposable source has not completed the four expected committed units.")
    with closing(sqlite3.connect(file.resolve().as_uri() + "?mode=ro", uri=True)) as target:
        target.execute("BEGIN")
        binding, next_offset, last_seq = target.execute("SELECT binding,next_offset,seq FROM checkpoint WHERE id=1").fetchone()
        if binding != expected_binding:
            raise ValueError("Witness belongs to another source, layout or generation.")
        receipts = target.execute("SELECT event,digest FROM receipt ORDER BY rowid").fetchall()
        accounts = dict(target.execute("SELECT id,cents FROM accounts"))
        if receipts != expected or balances != accounts or last_seq != "5":
            raise ValueError("Source and target sequences, balances or transaction contents differ.")
        return {"committedUnits": len(receipts), "lastSourceSequence": int(last_seq), "nextBrokerOffset": next_offset, "accounts": accounts}


if __name__ == "__main__":
    import pyodbc
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("state", type=Path)
    parser.add_argument("binding", help="Exact receiver binding including generation and native layout digest")
    args = parser.parse_args()
    with closing(pyodbc.connect(os.environ["PILOT_DB2_ODBC"], autocommit=False)) as source:
        print(json.dumps(reconcile(source, args.state, args.binding), sort_keys=True))
