"""Qualify one SQL release on development data, then publish the same bytes on production data."""

import argparse
from contextlib import closing
import hashlib
import json
from pathlib import Path
import re
import sys
from uuid import uuid4

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "warehouse"))
from load import source_url
from warehouse_item import ensure, Fabric

FIELDS = "shipment,revision_text,carrier,minutes_text,sla_text"
RAW_COLUMNS = "shipment VARCHAR(64) NOT NULL,revision_text VARCHAR(20) NOT NULL,carrier VARCHAR(64) NOT NULL,minutes_text VARCHAR(20) NOT NULL,sla_text VARCHAR(20) NOT NULL"
EXPECTED_SCHEMA = [
    ("batch_id", "varchar", 64),
    ("carrier", "varchar", 64),
    ("shipments", "bigint", None),
    ("on_time", "bigint", None),
    ("late_minutes", "bigint", None),
]


def sql_batches(script):
    return [s.strip() for s in re.split(r"(?im)^GO\s*$", script) if s.strip()]


def install_bases(conn):
    with closing(conn.cursor()) as cur:
        for statement in sql_batches((HERE / "foundation.sql").read_text()):
            cur.execute(statement)
    conn.commit()


def stage(conn, batch, expected_rows, populate):
    if not re.fullmatch(r"[A-Za-z0-9_-]{1,64}", batch) or expected_rows < 1:
        raise ValueError("Invalid source batch ID or raw count.")
    table = "dbo.DeliveryInput_" + uuid4().hex
    with closing(conn.cursor()) as cur:
        cur.execute(f"CREATE TABLE {table} ({RAW_COLUMNS})")
        conn.commit()
        try:
            populate(cur, table)
            conn.commit()
            cur.execute("UPDATE dbo.DeliveryWriteLock SET revision=revision+1 WHERE lock_id=1")
            cur.execute(f"SELECT COUNT_BIG(*) FROM {table}")
            if cur.fetchone()[0] != expected_rows:
                raise ValueError("Bronze row control mismatch.")
            cur.execute("SELECT COUNT_BIG(*) FROM bronze.DeliveryEvent WHERE batch_id=%s", (batch,))
            existing = cur.fetchone()[0]
            if existing:
                # Group counts preserve duplicate multiplicity when comparing two immutable deliveries.
                cur.execute(
                    f"SELECT {FIELDS},COUNT_BIG(*) FROM {table} GROUP BY {FIELDS} EXCEPT "
                    f"SELECT {FIELDS},COUNT_BIG(*) FROM bronze.DeliveryEvent WHERE batch_id=%s GROUP BY {FIELDS}",
                    (batch,),
                )
                if cur.fetchone() or existing != expected_rows:
                    raise ValueError("Previously landed batch differs from the supplied delivery.")
            else:
                cur.execute(
                    f"INSERT INTO bronze.DeliveryEvent(batch_id,{FIELDS}) SELECT %s,{FIELDS} FROM {table}",
                    (batch,),
                )
            conn.commit()
        except Exception:
            conn.rollback()
            raise
        finally:
            cur.execute(f"DROP TABLE {table}")
            conn.commit()


def fingerprint(release):
    return hashlib.sha256(release.encode("utf-8")).hexdigest()


def publish(conn, release, batch, controls):
    if (
        len(controls) != 4
        or not all(type(x) is int and x >= 0 for x in controls)
        or not 0 < controls[1] <= controls[0]
        or controls[2] > controls[1]
    ):
        raise ValueError("Invalid bronze and gold controls.")
    build = fingerprint(release)
    with closing(conn.cursor()) as cur:
        try:
            cur.execute("UPDATE dbo.DeliveryWriteLock SET revision=revision+1 WHERE lock_id=1")
            cur.execute("SELECT COUNT_BIG(*) FROM bronze.DeliveryEvent WHERE batch_id=%s", (batch,))
            if cur.fetchone()[0] != controls[0]:
                raise ValueError("Bronze is missing rows.")
            for statement in sql_batches(release):
                match = re.match(r"CREATE (PROCEDURE|VIEW) ((?:silver|gold)\.[A-Za-z]+)\b", statement)
                if not match:
                    raise ValueError("Release batches must define a silver or gold procedure or view.")
                cur.execute("SELECT OBJECT_ID(%s)", (match[2],))
                if cur.fetchone()[0] is not None:
                    statement = statement.replace("CREATE ", "ALTER ", 1)
                cur.execute(statement)
            cur.execute(
                "SELECT column_name,data_type,character_maximum_length FROM INFORMATION_SCHEMA.COLUMNS "
                "WHERE table_schema='gold' AND table_name='DeliveryPerformance' ORDER BY ordinal_position"
            )
            if list(cur.fetchall()) != EXPECTED_SCHEMA:
                raise ValueError("Published view breaks the existing consumer schema.")
            cur.execute("EXEC silver.ConformDeliveries %s", (batch,))
            cur.execute("EXEC gold.RefreshDeliveryBatch %s,%s,%s,%s", (batch, *controls[1:]))
            cur.execute(
                "SELECT source_rows,shipments,on_time,late_minutes FROM dbo.DeliveryRelease WHERE build_id=%s AND batch_id=%s",
                (build, batch),
            )
            stored = cur.fetchone()
            if stored is None:
                cur.execute(
                    "INSERT INTO dbo.DeliveryRelease VALUES (%s,%s,%s,%s,%s,%s)", (build, batch, *controls)
                )
            elif tuple(stored) != tuple(controls):
                raise ValueError("Release controls differ from its prior qualification.")
            cur.execute("UPDATE dbo.DeliveryWriteLock SET build_id=%s WHERE lock_id=1", (build,))
            conn.commit()
        except Exception:
            conn.rollback()
            raise
    return build


def require_qualified(dev, release, dev_batch, dev_controls):
    build = fingerprint(release)
    with closing(dev.cursor()) as cur:
        cur.execute(
            "SELECT source_rows,shipments,on_time,late_minutes FROM dbo.DeliveryRelease WHERE build_id=%s AND batch_id=%s",
            (build, dev_batch),
        )
        approved = cur.fetchone()
    if approved is None or tuple(approved) != tuple(dev_controls):
        raise ValueError(
            "The development warehouse has not qualified this release and its declared controls."
        )


def promote(dev, prod, release, dev_batch, prod_batch, dev_controls, prod_controls):
    require_qualified(dev, release, dev_batch, dev_controls)
    return publish(prod, release, prod_batch, prod_controls)


def live_connection(contract, warehouse, credential):
    import certifi
    import pytds

    host = ensure(contract, warehouse, False, Fabric(credential).request)
    return pytds.connect(
        host,
        database=warehouse,
        cafile=certifi.where(),
        validate_host=True,
        timeout=600,
        access_token_callable=lambda: credential.get_token("https://database.windows.net/.default").token,
    )


def main():
    from azure.identity import AzureCliCredential

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["land", "qualify", "promote"])
    parser.add_argument("--development", type=Path, required=True)
    parser.add_argument("--production", type=Path)
    parser.add_argument("--warehouse", required=True)
    parser.add_argument("--dev-batch", required=True)
    parser.add_argument(
        "--dev-controls",
        nargs=4,
        type=int,
        required=True,
        metavar=("RAW", "SHIPMENTS", "ON_TIME", "LATE_MINUTES"),
    )
    parser.add_argument("--prod-batch")
    parser.add_argument("--prod-controls", nargs=4, type=int)
    parser.add_argument(
        "--file", required=True, help="Immutable CSV in this target workspace's warehouse landing container"
    )
    args = parser.parse_args()
    dev_contract = json.loads(args.development.read_text(encoding="utf-8-sig"))
    prod_contract = json.loads(args.production.read_text(encoding="utf-8-sig")) if args.production else {}
    if args.action == "promote" and (
        not args.prod_batch
        or not args.prod_controls
        or not prod_contract
        or dev_contract["workspaceId"].lower() == prod_contract["workspaceId"].lower()
    ):
        parser.error(
            "Promotion requires distinct development and production workspaces, a production batch and its controls."
        )
    release = (HERE / "release.sql").read_text()
    credential = AzureCliCredential()
    with closing(live_connection(dev_contract, args.warehouse, credential)) as dev:
        target_contract = dev_contract if args.action in {"land", "qualify"} else prod_contract
        source = source_url(target_contract, args.file)

        def copy(cur, table):
            cur.execute(
                f"COPY INTO {table} FROM '{source}' WITH (FILE_TYPE='CSV',FIRSTROW=2,ROWTERMINATOR='0x0a',MAXERRORS=0,CREDENTIAL=(IDENTITY='Workspace Identity'))"
            )

        if args.action in {"land", "qualify"}:
            install_bases(dev)
            stage(dev, args.dev_batch, args.dev_controls[0], copy)
            if args.action == "qualify":
                print(publish(dev, release, args.dev_batch, args.dev_controls))
        else:
            require_qualified(dev, release, args.dev_batch, args.dev_controls)
            with closing(live_connection(prod_contract, args.warehouse, credential)) as prod:
                install_bases(prod)
                stage(prod, args.prod_batch, args.prod_controls[0], copy)
                print(
                    promote(
                        dev,
                        prod,
                        release,
                        args.dev_batch,
                        args.prod_batch,
                        args.dev_controls,
                        args.prod_controls,
                    )
                )


if __name__ == "__main__":
    main()
