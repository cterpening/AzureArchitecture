"""Initialize the empty disposable replay database with the sanitized opening balances."""
import argparse
import json
import os
from pathlib import Path
import re

from azure.identity import DefaultAzureCredential
from service import azure_connection
from trace import money


def seed(trace, connection):
    opening = trace["openingBalances"]
    if trace.get("version") != 1 or len(opening) < 2 or not all(re.fullmatch("[0-9a-f]{64}", k) for k in opening):
        raise ValueError("Opening balances have an invalid trace version or account key.")
    values = [(k, money(v)) for k, v in opening.items()]
    connection.autocommit = False
    try:
        cursor = connection.cursor()
        if cursor.execute("SELECT COUNT_BIG(*) FROM dbo.ZosPilotReceipt WITH (TABLOCKX,HOLDLOCK)").fetchval() or cursor.execute(
                "SELECT COUNT_BIG(*) FROM dbo.ZosPilotAccount WITH (TABLOCKX,HOLDLOCK)").fetchval():
            raise ValueError("Choose an empty, separately provisioned pilot database.")
        cursor.executemany("INSERT dbo.ZosPilotAccount (AccountKey,Balance) VALUES (?,?)", values)
        connection.commit()
    except Exception:
        connection.rollback()
        raise


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", type=Path)
    args = parser.parse_args()
    cn = azure_connection(DefaultAzureCredential(), os.environ["SQL_HOST"], os.environ["SQL_DATABASE"])
    try:
        seed(json.loads(args.trace.read_text()), cn)
    finally:
        cn.close()
