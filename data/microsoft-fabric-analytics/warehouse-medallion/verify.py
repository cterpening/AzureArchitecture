"""Exercise two independent TDS environments and their release, data-quality and compatibility gates."""

from contextlib import closing
import csv
import json
import base64
import os
from pathlib import Path
import pytds
from promote import FIELDS, fingerprint, install_bases, promote, publish, stage
from pipeline import pipeline

HERE = Path(__file__).resolve().parent


def connect(name):
    return pytds.connect(
        name,
        database="master",
        user="retail",
        password=os.environ["FIXTURE_SQL_PASSWORD"],
        login_timeout=40,
        timeout=120,
    )


def deliver(conn, batch, rows):
    def insert(cur, table):
        cur.executemany(f"INSERT INTO {table}({FIELDS}) VALUES (%s,%s,%s,%s,%s)", rows)

    stage(conn, batch, len(rows), insert)


def state(conn, batch):
    with closing(conn.cursor()) as cur:
        cur.execute(
            "SELECT carrier,shipments,on_time,late_minutes FROM gold.DeliveryPerformance WHERE batch_id=%s ORDER BY carrier",
            (batch,),
        )
        values = cur.fetchall()
        cur.execute(
            "SELECT (SELECT COUNT(*) FROM bronze.DeliveryEvent),(SELECT COUNT(*) FROM silver.Delivery),(SELECT COUNT(*) FROM dbo.DeliveryRelease)"
        )
        return values, cur.fetchone()


def reject(action, fragment):
    try:
        action()
    except (pytds.DatabaseError, ValueError) as exc:
        if fragment.lower() in str(exc).lower():
            return
        raise
    raise AssertionError("Missing rejection: " + fragment)


def verify():
    release = (HERE / "release.sql").read_text()
    with (HERE / "deliveries.csv").open(newline="") as f:
        reader = csv.reader(f)
        next(reader)
        dev_rows = list(reader)
    prod_rows = [*dev_rows, ["D4", "1", "Freight", "39", "40"]]
    controls = (5, 3, 1, 27)
    prod_controls = (6, 4, 2, 27)
    with closing(connect("development")) as dev, closing(connect("production")) as prod:
        install_bases(dev)
        install_bases(prod)
        deliver(dev, "dev-fixture", dev_rows)
        deliver(prod, "prod-live", prod_rows)
        reject(
            lambda: promote(dev, prod, release, "dev-fixture", "prod-live", controls, prod_controls),
            "not qualified",
        )
        assert publish(dev, release, "dev-fixture", controls) == fingerprint(release)
        assert promote(
            dev, prod, release, "dev-fixture", "prod-live", controls, prod_controls
        ) == fingerprint(release)
        expected = ([("FREIGHT", 2, 2, 0), ("PARCEL", 2, 0, 27)], (6, 4, 1))
        assert state(prod, "prod-live") == expected
        deliver(prod, "prod-live", list(reversed(prod_rows)))
        promote(dev, prod, release, "dev-fixture", "prod-live", controls, prod_controls)
        assert state(prod, "prod-live") == expected
        reject(lambda: deliver(prod, "prod-live", prod_rows[:-1]), "previously landed")
        changed = release.replace(
            "SELECT batch_id,carrier,shipments,on_time,late_minutes FROM gold.CarrierBatch",
            "SELECT batch_id,carrier,shipments,on_time,CAST(late_minutes AS INT) AS late_minutes FROM gold.CarrierBatch",
        )
        assert changed != release
        reject(lambda: publish(dev, changed, "dev-fixture", controls), "breaks the existing")
        reject(
            lambda: promote(dev, prod, changed, "dev-fixture", "prod-live", controls, prod_controls),
            "not qualified",
        )
        assert state(prod, "prod-live") == expected
        reject(
            lambda: promote(dev, prod, release, "dev-fixture", "prod-live", controls, (6, 4, 2, 26)),
            "Gold control totals",
        )
        assert state(prod, "prod-live") == expected
        deliver(prod, "malformed", [["D5", "1", "Parcel", "void", "45"]])
        reject(lambda: publish(prod, release, "malformed", (1, 1, 0, 0)), "Invalid delivery")
        deliver(prod, "ambiguous", [["D5", "1", "Parcel", "40", "45"], ["D5", "1", "Parcel", "50", "45"]])
        reject(lambda: publish(prod, release, "ambiguous", (2, 1, 1, 0)), "Conflicting values")
        assert state(prod, "prod-live") == (expected[0], (9, 4, 1))
        conn_id = "00000000-0000-0000-0000-000000000012"
        packaged = pipeline(conn_id, release)
        content = json.loads(base64.b64decode(packaged["definition"]["parts"][0]["payload"]))
        (activity,) = content["properties"]["activities"]
        assert activity["externalReferences"]["connection"] == conn_id
        assert activity["typeProperties"]["storedProcedureParameters"]["build"]["value"] == fingerprint(
            release
        )
        assert activity["typeProperties"]["storedProcedureName"] == "[gold].[ProcessDeliveryBatch]"
        deliver(prod, "daily", [["D6", "1", "Parcel", "50", "60"]])

        def pipeline_run(build, late):
            with closing(connect("production")) as client:
                client.autocommit = True
                with closing(client.cursor()) as cur:
                    cur.execute(
                        "EXEC gold.ProcessDeliveryBatch %s,%s,%s,%s,%s,%s", (build, "daily", 1, 1, 1, late)
                    )

        pipeline_run(fingerprint(release), 0)
        pipeline_run(fingerprint(release), 0)
        reject(lambda: pipeline_run(fingerprint(changed), 0), "differs from the installed release")
        reject(lambda: pipeline_run(fingerprint(release), 9), "Gold control totals")
        assert state(prod, "daily") == ([("PARCEL", 1, 1, 0)], (10, 5, 1))
        print(
            "Promoted the qualified SQL release across independent warehouses, rejected schema and data regressions, and ran the repeatable pipeline procedure for a later delivery."
        )


if __name__ == "__main__":
    verify()
