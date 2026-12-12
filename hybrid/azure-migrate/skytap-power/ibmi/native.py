"""Save a disposable IBM i library or restore its save file into a fresh pilot library."""
import argparse
import json
import os
from pathlib import Path
import re
import time
from uuid import uuid4


def library(value):
    if not re.fullmatch(r"PILOT[A-Z0-9]{1,5}", value):
        raise ValueError("Use a 6–10 character disposable library name starting with PILOT.")
    return value


def name(value):
    if not re.fullmatch("[A-Z][A-Z0-9]{0,9}", value):
        raise ValueError("Use an unqualified IBM i system object name.")
    return value


def rows(connection, statement, *parameters):
    return [list(row) for row in connection.cursor().execute(statement, *parameters).fetchall()]


def command(connection, text):
    connection.cursor().execute("CALL QSYS2.QCMDEXC(?)", text)


def exists(connection, lib):
    return bool(rows(connection, "SELECT OBJNAME FROM TABLE(QSYS2.OBJECT_STATISTICS('QSYS', '*LIB', ?))", lib))


def inventory(connection, lib):
    objects = rows(connection, "SELECT OBJNAME, OBJTYPE, OBJOWNER FROM TABLE(QSYS2.OBJECT_STATISTICS(?, '*ALL')) ORDER BY 1,2", lib)
    authorities = rows(connection, """SELECT SYSTEM_OBJECT_NAME, OBJECT_TYPE, AUTHORIZATION_NAME, OBJECT_AUTHORITY,
        OBJECT_OPERATIONAL, OBJECT_MANAGEMENT, OBJECT_EXISTENCE, OBJECT_ALTER, OBJECT_REFERENCE,
        DATA_READ, DATA_ADD, DATA_UPDATE, DATA_DELETE, DATA_EXECUTE, AUTHORIZATION_LIST FROM QSYS2.OBJECT_PRIVILEGES
        WHERE SYSTEM_OBJECT_SCHEMA=? ORDER BY 1,2,3""", lib)
    if not objects or not authorities:
        raise ValueError("The pilot inventory has no visible objects or authorities.")
    items = {(r[0].strip(), r[1].strip()) for r in objects}
    grantees = {item: set() for item in items}
    for row in authorities:
        item = (row[0].strip(), row[1].strip())
        if item not in grantees:
            raise ValueError("Authority inventory refers to an object outside the captured inventory.")
        grantees[item].add(row[2].strip())
    for object_name, object_type, owner in objects:
        if not owner or {"*PUBLIC", owner.strip()} - grantees[(object_name.strip(), object_type.strip())]:
            raise ValueError("Object authority visibility is incomplete. Use an authorized inventory profile.")
    if not {("PILOTDATA", "*FILE"), ("RUNRESULT", "*FILE")}.issubset(items):
        raise ValueError("Set up the representative input and batch-result files in the pilot library.")
    totals = rows(connection, f"SELECT COUNT(*), COALESCE(SUM(QTY*UNITPRICE),0) FROM {lib}.PILOTDATA")[0]
    if totals[0] < 1:
        raise ValueError("Supply representative items before capturing a baseline.")
    def normalized(result):
        return [[x.strip() if isinstance(x, str) else x for x in row] for row in result]
    return {"objects": normalized(objects), "authorities": normalized(authorities), "items": int(totals[0]), "totalMinorUnits": int(totals[1])}


def confirm_system(connection, expected):
    actual = rows(connection, "VALUES CURRENT SERVER")[0][0].strip()
    if actual != expected:
        raise ValueError("Connected IBM i relational database name differs from the selected system.")
    return actual


def save(connection, system, lib, transfer, savefile):
    confirm_system(connection, system)
    lib, transfer, savefile = library(lib), library(transfer), name(savefile)
    if lib == transfer:
        raise ValueError("The save-file library must be separate from the workload.")
    proof = inventory(connection, lib)
    command(connection, f"CRTSAVF FILE({transfer}/{savefile})")
    command(connection, f"SAVLIB LIB({lib}) DEV(*SAVF) SAVF({transfer}/{savefile}) PVTAUT(*YES)")
    return {"system": system, "library": lib, "saveFile": savefile, "inventory": proof}


def restore(connection, system, evidence, target, transfer, savefile, timeout=180):
    confirm_system(connection, system)
    source, target, transfer, savefile = library(evidence["library"]), library(target), library(transfer), name(savefile)
    if system == evidence["system"] or len({source, target, transfer}) != 3 or exists(connection, target):
        raise ValueError("Restore requires a different system, a fresh target library and a separate save-file library.")
    command(connection, f"RSTLIB SAVLIB({source}) DEV(*SAVF) SAVF({transfer}/{savefile}) RSTLIB({target}) OPTION(*NEW) ALWOBJDIF(*COMPATIBLE) PVTAUT(*YES)")
    actual = inventory(connection, target)
    if actual != evidence["inventory"]:
        raise ValueError("Restored objects, owners, authorities or source control totals differ.")
    token = uuid4().hex.upper()
    # The only dynamic identifiers are the restricted pilot library and a generated hex job marker.
    job_sql = (f"INSERT INTO {target}.RUNRESULT SELECT ''{token}'',COUNT(*),COALESCE(SUM(QTY*UNITPRICE),0) FROM {target}.PILOTDATA")
    command(connection, f"SBMJOB CMD(RUNSQL SQL('{job_sql}') COMMIT(*NONE) NAMING(*SQL)) JOB(PILOTCHECK) JOBQ(QGPL/QBATCH)")
    end = time.monotonic() + timeout
    while True:
        result = rows(connection, f"SELECT ITEMCOUNT,TOTAL FROM {target}.RUNRESULT WHERE RUNID=?", token)
        if result:
            if len(result) != 1 or [int(x) for x in result[0]] != [actual["items"], actual["totalMinorUnits"]]:
                raise ValueError("The submitted target job reported different control totals.")
            return {"targetSystem": system, "library": target, "objects": len(actual["objects"]),
                    "authorityRows": len(actual["authorities"]), "jobMarker": token, "items": actual["items"], "totalMinorUnits": actual["totalMinorUnits"]}
        if time.monotonic() >= end:
            raise TimeoutError("The target batch job did not publish its marker within the allowed time.")
        time.sleep(1)


if __name__ == "__main__":
    import pyodbc
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["prepare", "save", "restore"])
    parser.add_argument("system", help="Exact CURRENT SERVER value for this IBM i partition")
    parser.add_argument("workload_library")
    parser.add_argument("transfer_library")
    parser.add_argument("savefile")
    parser.add_argument("evidence", type=Path)
    args = parser.parse_args()
    cn = pyodbc.connect(os.environ["IBMI_ODBC_CONNECTION"], autocommit=True)
    try:
        if args.mode == "prepare":
            confirm_system(cn, args.system)
            command(cn, f"CRTSAVF FILE({library(args.transfer_library)}/{name(args.savefile)})")
        elif args.mode == "save":
            with args.evidence.open("x", encoding="utf-8") as file:
                json.dump(save(cn, args.system, args.workload_library, args.transfer_library, args.savefile), file, indent=2)
        else:
            proof = restore(cn, args.system, json.loads(args.evidence.read_text()), args.workload_library, args.transfer_library, args.savefile)
            print(json.dumps(proof, indent=2))
    finally:
        cn.close()
