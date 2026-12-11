"""Run one end of the isolated SQL and Azure Blob recovery drill."""
from contextlib import closing
import csv
import json
import os
from pathlib import Path
import socket
import sys

import pytds
from azure.core.exceptions import ResourceNotFoundError
from azure.storage.blob import ContainerClient

from checkpoint import capture, configuration, controls, data_rows, digest, encoded, prefix, restore, revision, source_ref
from load import FIELDS, initialize, load

PRIMARY = "00000000-0000-0000-0000-000000000011"
SECONDARY = "00000000-0000-0000-0000-000000000022"
ARCHIVE = "recovery-checkpoints"
SOURCE = source_ref("eastus2", PRIMARY, "RetailPrimary")


def seed(conn, batch, rows):
    def populate(cur, table):
        cur.executemany(f"INSERT INTO {table} ({FIELDS}) VALUES (%s,%s,%s,%s,%s,%s)", rows)
    load(conn, batch, len(rows), sum(int(row[4]) * int(row[5]) for row in rows), populate)


def snapshot(conn, container):
    container.create_container()
    initialize(conn)
    with closing(conn.cursor()) as cur:
        new = configuration(cur)["RetailCategorySales"].replace("CREATE VIEW", "ALTER VIEW", 1)
        new = new.replace("SELECT p.category", "SELECT 'regional-v2' AS definition_version,p.category", 1)
        cur.execute(new)
        conn.commit()
    with (Path(__file__).resolve().parents[1] / "warehouse" / "sales-001.csv").open() as sales:
        first = list(csv.reader(sales))[1:]
    seed(conn, "retail-001", first)
    approved = capture(conn, container, SOURCE)
    seed(conn, "retail-002", [("O103",1,"NAIL","Hardware",2,15)])
    incomplete = {**approved, "watermark": 2, "manifestSha256": "f" * 64}
    container.upload_blob(prefix(incomplete) + "data.json", b"interrupted checkpoint")
    base = prefix(approved)
    manifest = json.loads(container.download_blob(base + "manifest.json").readall())
    manifest["capturedAt"] = "2026-01-01T00:00:00+00:00"
    corrupted = {**approved, "manifestSha256": digest(encoded(manifest))}
    corrupt_base = prefix(corrupted)
    container.upload_blob(corrupt_base + "manifest.json", encoded(manifest))
    container.upload_blob(corrupt_base + "data.json", container.download_blob(base + "data.json").readall())
    container.upload_blob(corrupt_base + "configuration.json", b"altered module definitions")
    with closing(conn.cursor()) as cur:
        assert revision(cur) == 2 and controls(data_rows(cur)) == {"factRows": 5, "grossCents": 5780, "duplicates": 0}
    return {"approved": approved, "incomplete": incomplete, "corrupted": corrupted, "lastPrimaryWatermark": 2}


def recover(conn, container, record):
    try:
        socket.create_connection(("primary", 1433), timeout=1).close()
    except OSError:
        pass
    else:
        raise AssertionError("Recovery client can reach the primary.")
    result = restore(conn, container, record["approved"], "westus2", SECONDARY)
    assert result["watermark"] == 1 and result["duplicates"] == 0
    with closing(conn.cursor()) as cur:
        cur.execute("SELECT definition_version,category,sale_lines,gross_cents FROM dbo.RetailCategorySales ORDER BY category")
        assert cur.fetchall() == [("regional-v2","Hardware",2,350), ("regional-v2","Tools",2,5400)]
    return {**result, "lastPrimaryWatermark": record["lastPrimaryWatermark"],
            "unprotectedRevisions": record["lastPrimaryWatermark"] - result["watermark"], "reportDefinition": "regional-v2"}


def repeat_and_reject(conn, container, record):
    try:
        restore(conn, container, record["incomplete"], "westus2", SECONDARY)
    except ResourceNotFoundError:
        pass
    else:
        raise AssertionError("Accepted an unpublished checkpoint.")
    try:
        restore(conn, container, record["corrupted"], "westus2", SECONDARY)
    except ValueError as err:
        assert "checksum mismatch" in str(err)
    else:
        raise AssertionError("Accepted a corrupted configuration.")
    repeated = restore(conn, container, record["approved"], "westus2", SECONDARY)
    assert repeated["watermark"] == 1 and repeated["factRows"] == 4 and repeated["grossCents"] == 5750
    seed(conn, "standby-002", [("O105",1,"NAIL","Hardware",2,15)])
    try:
        restore(conn, container, record["approved"], "westus2", SECONDARY)
    except ValueError as err:
        assert "different recovery point" in str(err)
    else:
        raise AssertionError("Accepted a conflicting populated target.")
    with closing(conn.cursor()) as cur:
        assert revision(cur) == 2 and controls(data_rows(cur))["grossCents"] == 5780
    return {"repeatDuplicateCount": repeated["duplicates"], "rejected": ["incomplete", "corrupted", "divergent target"]}


if __name__ == "__main__":
    mode = sys.argv[1]
    with ContainerClient.from_connection_string(os.environ["BLOB_TEST_CONNECTION"], ARCHIVE) as archive, closing(
        pytds.connect("primary" if mode == "capture" else "secondary", database="master", user="retail",
                      password=os.environ["FIXTURE_SQL_PASSWORD"])
    ) as warehouse:
        if mode == "capture":
            print(json.dumps(snapshot(warehouse, archive)))
        elif mode == "restore":
            print(json.dumps(recover(warehouse, archive, json.load(sys.stdin))))
        elif mode == "repeat":
            print(json.dumps(repeat_and_reject(warehouse, archive, json.load(sys.stdin))))
        else:
            raise ValueError("Unknown fixture phase.")
