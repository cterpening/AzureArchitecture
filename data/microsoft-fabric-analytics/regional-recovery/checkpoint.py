"""Publish and restore application-consistent Fabric retail warehouse checkpoints in a secondary Azure blob account."""
import argparse
from contextlib import closing
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import sys
import time
from uuid import UUID

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "warehouse"))
from load import initialize
from warehouse_item import Fabric, ensure

TABLES = {
    "RetailBatch": ("batch_id,source_rows,source_cents", "batch_id"),
    "RetailProduct": ("sku,category", "sku"),
    "RetailSale": ("order_no,line_no,sku,units,unit_cents,batch_id", "order_no,line_no"),
}
MODULES = {"ReconcileRetailSales": "PROCEDURE", "RetailCategorySales": "VIEW"}


def encoded(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()


def digest(data):
    return hashlib.sha256(data).hexdigest()


def location(region):
    if not re.fullmatch("[a-z0-9]{3,32}", region):
        raise ValueError("Supply an Azure region code.")
    return region


def source_ref(region, workspace, warehouse):
    if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_-]{1,63}", warehouse):
        raise ValueError("Invalid source warehouse name.")
    return {"workspaceId": str(UUID(workspace)), "warehouse": warehouse, "region": location(region)}


def revision(cur):
    cur.execute("SELECT lock_id,revision FROM dbo.RetailLoadLock")
    rows = cur.fetchall()
    if len(rows) != 1 or rows[0][0] != 1 or rows[0][1] < 0:
        raise ValueError("Invalid reconciliation watermark.")
    return rows[0][1]


def configuration(cur):
    definitions = {}
    for name, kind in MODULES.items():
        cur.execute("SELECT definition FROM sys.sql_modules WHERE object_id=OBJECT_ID(%s)", ("dbo." + name,))
        row = cur.fetchone()
        head = rf"^(?:CREATE OR ALTER|CREATE|ALTER)\s+{kind}\s+dbo\.{name}\b"
        if not row or not row[0] or not re.match(head, row[0].strip(), re.I):
            raise ValueError(f"Cannot read the deployed definition of dbo.{name}.")
        definitions[name] = re.sub(head, f"CREATE {kind} dbo.{name}", row[0].strip(), 1, re.I).replace("\r\n", "\n")
    return definitions


def data_rows(cur):
    data = {}
    for table, (fields, order) in TABLES.items():
        cur.execute(f"SELECT {fields} FROM dbo.{table} ORDER BY {order}")
        data[table] = [list(row) for row in cur.fetchall()]
    return data


def controls(data):
    if set(data) != set(TABLES):
        raise ValueError("Incomplete warehouse tables.")
    receipts = {batch: [rows, cents] for batch, rows, cents in data["RetailBatch"]}
    totals = {}
    products = dict(data["RetailProduct"])
    keys = set()
    for order, line, sku, units, cents, batch in data["RetailSale"]:
        if sku not in products or units < 1 or cents < 0:
            raise ValueError("Invalid warehouse fact.")
        keys.add((order, line))
        sums = totals.setdefault(batch, [0, 0])
        sums[0] += 1
        sums[1] += units * cents
    duplicates = len(data["RetailSale"]) - len(keys)
    if (duplicates or len(receipts) != len(data["RetailBatch"]) or len(products) != len(data["RetailProduct"])
            or totals != receipts):
        raise ValueError("Warehouse keys or batch control totals disagree.")
    return {"factRows": len(keys), "grossCents": sum(c for _, c in totals.values()), "duplicates": duplicates}


def put(container, name, value):
    from azure.core.exceptions import ResourceExistsError
    blob = container.get_blob_client(name)
    try:
        blob.upload_blob(value, overwrite=False)
    except ResourceExistsError:
        pass
    if blob.download_blob().readall() != value:
        raise ValueError("Checkpoint upload verification failed.")


def prefix(ticket):
    src = ticket["source"]
    seq, sha = ticket["watermark"], ticket["manifestSha256"]
    source_ref(src["region"], src["workspaceId"], src["warehouse"])
    if type(seq) is not int or seq < 0 or not re.fullmatch("[a-f0-9]{64}", sha):
        raise ValueError("Invalid approved recovery point.")
    return f'{src["workspaceId"]}/{src["warehouse"]}/{seq:020d}/{sha}/'


def capture(conn, container, source):
    with closing(conn.cursor()) as cur:
        start = revision(cur)
        config = configuration(cur)
        data = data_rows(cur)
        if configuration(cur) != config or revision(cur) != start:
            raise RuntimeError("Source changed during capture. Retry the checkpoint.")
    conn.rollback()
    payloads = {"data": encoded(data), "configuration": encoded(config)}
    manifest = {"version": 1, "source": source, "watermark": start, "capturedAt": datetime.now(timezone.utc).isoformat(),
                "controls": controls(data), "objects": {k: digest(v) for k, v in payloads.items()}}
    raw_manifest = encoded(manifest)
    ticket = {"source": source, "watermark": start, "manifestSha256": digest(raw_manifest)}
    base = prefix(ticket)
    for name, value in payloads.items():
        put(container, base + name + ".json", value)
    put(container, base + "manifest.json", raw_manifest)
    return ticket


def read_verified(container, name, expected):
    raw = container.get_blob_client(name).download_blob().readall()
    if digest(raw) != expected:
        raise ValueError("Checkpoint checksum mismatch for " + name)
    return json.loads(raw)


def restore(conn, container, ticket, target_region, target_workspace):
    started = time.perf_counter()
    base = prefix(ticket)
    if (location(target_region) == ticket["source"]["region"] or
            str(UUID(target_workspace)) == ticket["source"]["workspaceId"]):
        raise ValueError("Recovery requires a separate region and Fabric workspace.")
    manifest = read_verified(container, base + "manifest.json", ticket["manifestSha256"])
    if manifest["version"] != 1 or manifest["source"] != ticket["source"] or manifest["watermark"] != ticket["watermark"]:
        raise ValueError("Recovery point differs from the approved ticket.")
    data, config = [read_verified(container, base + key + ".json", manifest["objects"][key])
                    for key in ("data", "configuration")]
    if set(config) != set(MODULES) or controls(data) != manifest["controls"]:
        raise ValueError("Configuration or warehouse controls disagree.")
    with closing(conn.cursor()) as cur:
        cur.execute("SELECT OBJECT_ID('dbo.RetailLoadLock')")
        fresh = cur.fetchone()[0] is None
        if fresh:
            for name in (*TABLES, *MODULES, "RetailStage"):
                cur.execute("SELECT OBJECT_ID(%s)", ("dbo." + name,))
                if cur.fetchone()[0] is not None:
                    raise ValueError("Recovery requires an empty warehouse or an exact restored point.")
    conn.rollback()
    if fresh:
        initialize(conn)
    with closing(conn.cursor()) as cur:
        empty = revision(cur) == 0 and not any(data_rows(cur).values())
        installed = configuration(cur)
    conn.rollback()
    if empty and installed != config:
        # Keep module DDL outside the Fabric data transaction. The standby stays offline until validation.
        conn.autocommit = True
        try:
            with closing(conn.cursor()) as cur:
                for name, kind in MODULES.items():
                    definition = config[name]
                    if not definition.startswith(f"CREATE {kind} dbo.{name}"):
                        raise ValueError("Unexpected deployed SQL module.")
                    cur.execute(definition.replace("CREATE ", "ALTER ", 1))
        finally:
            conn.autocommit = False
    with closing(conn.cursor()) as cur:
        try:
            # The same write fence protects normal loads and parallel restores.
            cur.execute("UPDATE dbo.RetailLoadLock SET revision=revision WHERE lock_id=1")
            prior = revision(cur)
            existing = data_rows(cur)
            if any(existing.values()) or prior > 0:
                if prior != ticket["watermark"] or existing != data or configuration(cur) != config:
                    raise ValueError("Target already contains a different recovery point.")
            else:
                for table, (fields, _) in TABLES.items():
                    if data[table]:
                        params = ",".join(["%s"] * len(fields.split(",")))
                        cur.executemany(f"INSERT INTO dbo.{table} ({fields}) VALUES ({params})", data[table])
                cur.execute("UPDATE dbo.RetailLoadLock SET revision=%s WHERE lock_id=1", (ticket["watermark"],))
            if data_rows(cur) != data or configuration(cur) != config or revision(cur) != ticket["watermark"]:
                raise ValueError("Target data, configuration or watermark verification failed.")
            conn.commit()
        except Exception:
            conn.rollback()
            raise
    return {**manifest["controls"], "watermark": ticket["watermark"], "configurationSha256": manifest["objects"]["configuration"],
            "capturedAt": manifest["capturedAt"], "recoverySeconds": round(time.perf_counter() - started, 4)}


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("operation", choices=("capture", "restore"))
    cli.add_argument("--archive", type=Path, required=True, help="Secondary recoveryContract JSON")
    cli.add_argument("--source-contract", type=Path, help="Primary warehouseContract JSON for capture")
    cli.add_argument("--source-region", help="Verified location of the primary capacity")
    cli.add_argument("--warehouse", required=True, help="Existing source or isolated standby Warehouse item name")
    cli.add_argument("--ticket", type=Path, required=True, help="Trusted ticket output for capture or approved ticket input for recovery")
    args = cli.parse_args()
    from azure.identity import DefaultAzureCredential
    from azure.storage.blob import ContainerClient
    import certifi
    import pytds
    archive = json.loads(args.archive.read_text(encoding="utf-8-sig"))
    if not re.fullmatch(r"https://[a-z0-9]{3,24}\.blob\.core\.windows\.net/recovery-checkpoints", archive["archiveUrl"]):
        raise ValueError("Expected a deployed public Azure secondary archive contract.")
    if args.operation == "capture":
        if not args.source_contract or not args.source_region or args.ticket.exists():
            cli.error("Capture requires source contract, source region and a new ticket path.")
        workspace = json.loads(args.source_contract.read_text(encoding="utf-8-sig"))
        source = source_ref(args.source_region, workspace["workspaceId"], args.warehouse)
        if archive["region"] == source["region"] or str(UUID(archive["workspaceId"])) == source["workspaceId"]:
            cli.error("Deploy a separate secondary capacity, workspace and archive location.")
    else:
        workspace = archive
        ticket = json.loads(args.ticket.read_text(encoding="utf-8-sig"))
    credential = DefaultAzureCredential()
    endpoint = ensure(workspace, args.warehouse, False, Fabric(credential).request)
    with ContainerClient.from_container_url(archive["archiveUrl"], credential=credential) as container, closing(
        pytds.connect(endpoint, database=args.warehouse, cafile=certifi.where(), validate_host=True, timeout=300,
                      access_token_callable=lambda: credential.get_token("https://database.windows.net/.default").token)
    ) as conn:
        if args.operation == "capture":
            ticket = capture(conn, container, source)
            with args.ticket.open("x", encoding="utf-8") as out:
                json.dump(ticket, out, indent=2)
            print(json.dumps(ticket))
        else:
            print(json.dumps(restore(conn, container, ticket, archive["region"], archive["workspaceId"])))


if __name__ == "__main__":
    main()
