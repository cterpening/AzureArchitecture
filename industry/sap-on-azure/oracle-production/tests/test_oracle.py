"""Exercise SAP-shaped HTTP reads across an actual Oracle Free Data Pump logical restore."""

from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import sys
import threading
import time
import unittest
from uuid import uuid4

import oracledb

ROOT = Path(__file__).resolve().parents[1]
ORACLE = ROOT.parents[2] / "hybrid" / "azure-migrate" / "oracle"
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ORACLE))
from continuity import business_entity, primary_state
from rehearse import receipt
from test_datapump import pump


@contextmanager
def gateway(dsn, schema, password, identifier):
    class Gateway(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_GET(self):
            if self.path != f"/sap/opu/odata/pilot/Receipts('{identifier}')":
                self.send_error(404)
                return
            with (
                oracledb.connect(user=schema, password=password, dsn=dsn) as connection,
                connection.cursor() as cursor,
            ):
                row = cursor.execute(
                    """select r.receipt_id, count(*), sum(l.amount_cents)
                      from migration_proof_receipt r join migration_proof_line l on l.receipt_id=r.receipt_id
                      where r.receipt_id=:id group by r.receipt_id""",
                    id=identifier,
                ).fetchone()
            if not row:
                self.send_error(404)
                return
            body = json.dumps(
                {"d": {"Receipt": row[0], "Lines": row[1], "Amount": row[2]}}
            ).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    http = ThreadingHTTPServer(("127.0.0.1", 0), Gateway)
    thread = threading.Thread(target=http.serve_forever, daemon=True)
    thread.start()
    try:
        yield f"http://127.0.0.1:{http.server_port}/sap/opu/odata/pilot/Receipts('{identifier}')"
    finally:
        http.shutdown()
        http.server_close()
        thread.join()


@unittest.skipUnless(
    os.getenv("ORACLE_PROOF_SYSTEM_PASSWORD"),
    "Requires a disposable loopback Oracle Free PDB",
)
class LogicalRecovery(unittest.TestCase):
    def test_original_and_reopened_business_fields(self):
        dsn = os.environ["ORACLE_PROOF_DSN"]
        if not dsn.startswith("127.0.0.1:") or not dsn.upper().endswith("/FREEPDB1"):
            raise ValueError("Use a disposable local Oracle Free PDB.")
        tag = uuid4().hex[:10].upper()
        source, target = "S" + tag, "T" + tag
        password = "A" + uuid4().hex
        identifier = str(uuid4())
        fields = ["Lines", "Amount"]
        with oracledb.connect(
            user="SYSTEM", password=os.environ["ORACLE_PROOF_SYSTEM_PASSWORD"], dsn=dsn
        ) as admin:
            with self.assertRaisesRegex(ValueError, "Data Guard primary"):
                primary_state(admin, ["PRDA", "PRDB"])
            with admin.cursor() as cur:
                for schema in (source, target):
                    cur.execute(
                        f'create user {schema} identified by "{password}" default tablespace users quota 20m on users'
                    )
                    cur.execute(f"grant create session,create table to {schema}")
            with oracledb.connect(
                user=source, password=password, dsn=dsn
            ) as connection:
                with connection.cursor() as cur:
                    for sql in (ORACLE / "schema.sql").read_text().split(";"):
                        if sql.strip():
                            cur.execute(sql)
                receipt(connection, identifier, [16500, -500, 250], write=True)
            with gateway(dsn, source, password, identifier) as url:
                baseline = business_entity(url, None, "Receipt", identifier, fields)
            started = time.monotonic()
            dump = "sap_" + tag + ".dmp"
            pump(admin, "EXPORT", source, target, dump, "E" + tag)
            pump(admin, "IMPORT", source, target, dump, "I" + tag)
            with gateway(dsn, target, password, identifier) as url:
                actual = business_entity(url, None, "Receipt", identifier, fields)
                self.assertEqual(actual, baseline)
                with self.assertRaisesRegex(ValueError, "requested pilot"):
                    business_entity(url, None, "Receipt", str(uuid4()), fields)
            print(
                json.dumps(
                    {
                        "restored_lines": 3,
                        "restored_minor_units": 16250,
                        "entity_sha256": actual["sha256"],
                        "local_logical_restore_and_reopen_seconds": round(
                            time.monotonic() - started, 3
                        ),
                    }
                )
            )
