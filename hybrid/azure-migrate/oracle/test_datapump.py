"""Restore the two synthetic receipt tables in a separate schema on a disposable loopback Oracle Free instance."""

import json
import os
from pathlib import Path
import time
import unittest
from uuid import uuid4

import oracledb
from rehearse import receipt


def pump(admin, mode, source, target, dump, job):
    with admin.cursor() as cursor:
        handle = cursor.callfunc("DBMS_DATAPUMP.OPEN", int, [mode, "TABLE", None, job])
        try:
            cursor.callproc("DBMS_DATAPUMP.ADD_FILE", [handle, dump, "DATA_PUMP_DIR"])
            if mode == "EXPORT":
                cursor.callproc(
                    "DBMS_DATAPUMP.METADATA_FILTER",
                    [handle, "SCHEMA_EXPR", f"IN ('{source}')"],
                )
                cursor.callproc(
                    "DBMS_DATAPUMP.METADATA_FILTER",
                    [
                        handle,
                        "NAME_EXPR",
                        "IN ('MIGRATION_PROOF_RECEIPT','MIGRATION_PROOF_LINE')",
                        "TABLE",
                    ],
                )
            else:
                cursor.callproc(
                    "DBMS_DATAPUMP.METADATA_REMAP",
                    [handle, "REMAP_SCHEMA", source, target],
                )
            cursor.callproc("DBMS_DATAPUMP.START_JOB", [handle])
            state = cursor.var(str, 80)
            cursor.callproc("DBMS_DATAPUMP.WAIT_FOR_JOB", [handle, state])
            if state.getvalue() != "COMPLETED":
                raise ValueError("Data Pump returned " + str(state.getvalue()))
        except Exception:
            try:
                cursor.callproc("DBMS_DATAPUMP.DETACH", [handle])
            except oracledb.Error:
                pass
            raise


def snapshot(connection):
    with connection.cursor() as cur:
        columns = cur.execute("""
            select table_name,column_name,data_type,data_precision,data_scale,nullable
            from user_tab_columns where table_name in ('MIGRATION_PROOF_RECEIPT','MIGRATION_PROOF_LINE')
            order by table_name,column_id
        """).fetchall()
        keys = cur.execute("""
            select c.table_name, c.constraint_type, cols.column_name, cols.position
            from user_constraints c join user_cons_columns cols on c.constraint_name=cols.constraint_name
            where c.table_name in ('MIGRATION_PROOF_RECEIPT','MIGRATION_PROOF_LINE') and c.constraint_type in ('P','R')
            order by c.table_name,c.constraint_type,cols.position
        """).fetchall()
        ledger = cur.execute("""
            select receipt_id,count(*),sum(amount_cents) from migration_proof_line group by receipt_id order by receipt_id
        """).fetchall()
        return columns, keys, ledger


@unittest.skipUnless(
    os.getenv("ORACLE_PROOF_SYSTEM_PASSWORD"),
    "Requires a disposable Oracle Free loopback PDB.",
)
class LogicalRestore(unittest.TestCase):
    def test_restore_and_reconnect(self):
        dsn = os.environ["ORACLE_PROOF_DSN"]
        if not dsn.startswith("127.0.0.1:") or not dsn.upper().endswith("/FREEPDB1"):
            raise ValueError("Run only on a disposable loopback Oracle Free PDB.")
        tag = uuid4().hex[:12].upper()
        source, target = "S" + tag, "T" + tag
        secret = "A" + uuid4().hex
        identifier = str(uuid4())
        with oracledb.connect(
            user="SYSTEM", password=os.environ["ORACLE_PROOF_SYSTEM_PASSWORD"], dsn=dsn
        ) as admin:
            with admin.cursor() as cur:
                for schema in (source, target):
                    cur.execute(
                        f'create user {schema} identified by "{secret}" default tablespace users quota 20m on users'
                    )
                    cur.execute(f"grant create session, create table to {schema}")
            with oracledb.connect(user=source, password=secret, dsn=dsn) as initial:
                with initial.cursor() as cur:
                    for sql in (
                        Path(__file__).with_name("schema.sql").read_text().split(";")
                    ):
                        if sql.strip():
                            cur.execute(sql)
                original = receipt(initial, identifier, [12345, -40, 700], True)
                before = snapshot(initial)
            start = time.monotonic()
            dump = "proof_" + tag + ".dmp"
            pump(admin, "EXPORT", source, target, dump, "E" + tag)
            pump(admin, "IMPORT", source, target, dump, "I" + tag)
            with oracledb.connect(user=target, password=secret, dsn=dsn) as restored:
                self.assertEqual(snapshot(restored), before)
                self.assertEqual(
                    receipt(restored, identifier, [12345, -40, 700]), original
                )
                second = receipt(restored, str(uuid4()), [250, 125], True)
            with oracledb.connect(user=target, password=secret, dsn=dsn) as reconnected:
                self.assertEqual(
                    receipt(reconnected, second["receipt"], [250, 125]), second
                )
            print(
                json.dumps(
                    {
                        "schema_columns": len(before[0]),
                        "constraint_columns": len(before[1]),
                        "restored_cents": original["total_cents"],
                        "new_cents": second["total_cents"],
                        "local_pump_and_reconnect_seconds": round(
                            time.monotonic() - start, 2
                        ),
                    }
                )
            )


if __name__ == "__main__":
    unittest.main()
