"""Capture before/after evidence for one Rocket RDRS Db2-to-Azure SQL trial."""
import argparse
from hashlib import sha256
import json
import os
from pathlib import Path
import re

INITIAL = {"A": [1000,0], "B": [2000,0]}
STOPPED = {"A": [1125,2], "B": [2000,0], "C": [300,1]}
FINAL = {"A": [1025,3], "B": [2100,3]}
UNITS = [
    [("I","C",None,300,1)],
    [("U","A",1000,1125,2)],
    [("U","A",1125,1025,3),("U","B",2000,2100,3)],
    [("D","C",300,None,1)],
]
BEFORE = [["INSERT INTO ZPILOT.CDC_ACCOUNT VALUES ('C',300,1)"],
          ["UPDATE ZPILOT.CDC_ACCOUNT SET CREDIT_CENTS=1125,REVISION_NO=2 WHERE ACCOUNT_ID='A'"]]
AFTER = [["UPDATE ZPILOT.CDC_ACCOUNT SET CREDIT_CENTS=1025,REVISION_NO=3 WHERE ACCOUNT_ID='A'",
          "UPDATE ZPILOT.CDC_ACCOUNT SET CREDIT_CENTS=2100,REVISION_NO=3 WHERE ACCOUNT_ID='B'"],
         ["DELETE FROM ZPILOT.CDC_ACCOUNT WHERE ACCOUNT_ID='C'"]]


def snapshot(cursor, table):
    return {row[0].strip(): [int(row[1]),int(row[2])] for row in cursor.execute("SELECT ACCOUNT_ID,CREDIT_CENTS,REVISION_NO FROM " + table)}


def observation(cursor, anchor):
    query = """SELECT OBSERVED_ID,TARGET_TRANSACTION,OP,ACCOUNT_ID,BEFORE_CENTS,AFTER_CENTS,REVISION_NO
               FROM dbo.CdcPilotObservation WHERE OBSERVED_ID>? ORDER BY OBSERVED_ID"""
    return [list(row) for row in cursor.execute(query, anchor)]


def compare(rows, expected):
    groups, completed = [], set()
    prior_id = -1
    prior_tx = None
    for idx, tx, op, key, before, after, revision in rows:
        if idx <= prior_id:
            raise ValueError("Target observation positions are not strictly increasing.")
        if tx != prior_tx:
            if tx in completed:
                raise ValueError("A target transaction appears in noncontiguous positions.")
            completed.add(tx)
            groups.append([])
        groups[-1].append((op.strip(),key.strip(),before,after,revision))
        prior_id,prior_tx = idx,tx
    if [sorted(g) for g in groups] != [sorted(g) for g in expected]:
        raise ValueError("Target apply lost, repeated, reordered or split a committed source unit.")
    return len(groups)


def vendor_evidence(path, position):
    data = path.read_bytes()
    if not position or len(position) > 512 or position.encode("utf-8") not in data:
        raise ValueError("The supplied native checkpoint does not occur in the operator's exported product text.")
    return {"position":position,"evidenceSha256":sha256(data).hexdigest()}


def write(path, content):
    with path.open("x",encoding="utf-8") as file:
        json.dump(content,file,indent=2)


def source_phase(connection, phase):
    expected = ([INITIAL, dict(INITIAL, C=[300,1]), STOPPED] if phase == "before" else
                [STOPPED, dict(FINAL, C=[300,1]), FINAL])
    current = snapshot(connection.cursor(), "ZPILOT.CDC_ACCOUNT")
    if current not in expected:
        raise ValueError("Source rows do not match a known checkpoint for the requested pilot phase.")
    start = expected.index(current)
    if phase == "after" and start == 0:
        connection.cursor().execute("INSERT INTO ZPILOT.CDC_ACCOUNT VALUES ('ROLLBACK',999,9)")
        connection.rollback()
    for unit in (BEFORE if phase == "before" else AFTER)[start:]:
        try:
            for statement in unit:
                connection.cursor().execute(statement)
            connection.commit()
        except Exception:
            connection.rollback()
            raise


def check(phase, source_rows, target_rows, anchor, changes, previous=None, position=None, resumed=None):
    expected = {"initial": INITIAL, "stopped": STOPPED, "final": FINAL}[phase]
    if source_rows != expected or target_rows != expected:
        raise ValueError("Source and target rows differ at the selected phase.")
    if phase == "initial":
        return {"phase":phase, "anchor":anchor, "rows":expected}
    if phase == "stopped":
        if previous["phase"] != "initial" or previous["anchor"] != anchor or not position:
            raise ValueError("A full-load baseline and vendor stop position are required.")
        return {"phase":phase, "anchor":anchor, "checkpoint":position, "units":compare(changes,UNITS[:2])}
    if (previous["phase"]!="stopped" or previous["anchor"] != anchor or not position or not resumed
            or resumed["position"] != previous["checkpoint"]["position"] or position["position"] == resumed["position"]):
        raise ValueError("The native resumed position does not match the saved position, or it did not advance.")
    return {"phase":phase,"anchor":anchor,"units":compare(changes,UNITS),"resume":resumed,"finalCheckpoint":position,"rows":expected}


if __name__ == "__main__":
    import pyodbc
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("phase",choices=["initial","before","stopped","after","final"])
    parser.add_argument("source_database",help="Exact Db2 CURRENT SERVER for the approved pilot source")
    parser.add_argument("target_database",help="Exact SQL DB_NAME() for the approved pilot target")
    parser.add_argument("--process", required=True, help="Name of the licensed RDRS pilot process pair")
    parser.add_argument("--previous",type=Path)
    parser.add_argument("--out",type=Path)
    parser.add_argument("--position")
    parser.add_argument("--position-log",type=Path)
    parser.add_argument("--resumed-position")
    parser.add_argument("--resume-log",type=Path)
    args = parser.parse_args()
    source = pyodbc.connect(os.environ["RDRS_SOURCE_ODBC"],autocommit=False)
    target = pyodbc.connect(os.environ["RDRS_TARGET_ODBC"],autocommit=True)
    try:
        if (source.cursor().execute("VALUES CURRENT SERVER").fetchval().strip()!=args.source_database or
                target.cursor().execute("SELECT DB_NAME()").fetchval()!=args.target_database):
            raise ValueError("The connected source or target database differs from the approved pilot.")
        if args.phase in {"before","after"}:
            source_phase(source,args.phase)
        else:
            if not args.out:
                parser.error("Evidence phases require a fresh --out file.")
            old = json.loads(args.previous.read_text()) if args.previous else None
            scope = {"source":args.source_database,"target":args.target_database,"process":args.process}
            if old is not None and old.get("scope") != scope:
                raise ValueError("Previous evidence belongs to a different source, target or replication process.")
            if args.phase != "initial" and old is None:
                parser.error("Supply the prior phase's evidence with --previous.")
            anchor = old["anchor"] if old else target.cursor().execute("SELECT COALESCE(MAX(OBSERVED_ID),0) FROM dbo.CdcPilotObservation").fetchval()
            result = check(args.phase,snapshot(source.cursor(),"ZPILOT.CDC_ACCOUNT"),snapshot(target.cursor(),"dbo.CdcPilotAccount"),
                           anchor,observation(target.cursor(),anchor),old,
                           vendor_evidence(args.position_log,args.position) if args.position_log else None,
                           vendor_evidence(args.resume_log,args.resumed_position) if args.resume_log else None)
            result["scope"] = scope
            write(args.out,result)
    finally:
        target.close()
        source.close()
