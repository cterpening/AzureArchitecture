"""Run the published notebook cells with real Spark SQL and Delta on a disposable warehouse."""
import json
from pathlib import Path
import tempfile

from pyspark.sql import SparkSession

from build_notebook import notebook


def verify():
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        spark = (SparkSession.builder.master("local[2]").appName("fabric-greenfield-fixture")
                 .config("spark.sql.warehouse.dir", (work / "warehouse").as_uri())
                 .config("spark.sql.extensions", "io.delta.sql.DeltaSparkSessionExtension")
                 .config("spark.sql.catalog.spark_catalog", "org.apache.spark.sql.delta.catalog.DeltaCatalog")
                 .config("spark.sql.shuffle.partitions", "2").config("spark.ui.enabled", "false").getOrCreate())
        spark.sparkContext.setLogLevel("ERROR")
        try:
            state = {"spark": spark}
            cells = notebook()["cells"]
            for cell in cells[:2]:
                exec(compile("".join(cell["source"]), "<notebook>", "exec"), state)
            fixture = Path(__file__).with_name("orders-demo.jsonl")
            state["source"] = str(fixture)
            exec(compile("".join(cells[2]["source"]), "<notebook>", "exec"), state)
            def totals():
                return {r.region: (r.orders, r.net_cents) for r in spark.table(state["GOLD"]).collect()}
            assert totals() == {"East": (1, 650), "West": (1, 200)}
            run = state["load_batch"]
            run(spark, str(fixture), "demo-001")
            assert spark.table(state["BRONZE"]).count() == 4
            def write(name, rows):
                path = work / name
                path.write_text("\n".join(json.dumps(r) for r in rows) + "\n")
                return str(path)
            correction = {"order_id": "A", "revision": 3, "region": "West", "net_cents": 610}
            path = write("next.jsonl", [correction])
            run(spark, path, "demo-002")
            assert totals() == {"West": (2, 810)}
            latest = spark.table(state["SILVER"]).where("order_id='A'").first()
            assert (latest.revision, latest.source_batch) == (3, "demo-002")
            for other, batch in ((path, "demo-001"), (write("conflict.jsonl", [correction | {"net_cents": 900}]), "demo-003")):
                try:
                    run(spark, other, batch)
                except ValueError:
                    pass
                else:
                    raise AssertionError("Conflicting source data was accepted")
            assert spark.table(state["BRONZE"]).count() == 5 and totals() == {"West": (2, 810)}
        finally:
            spark.stop()


if __name__ == "__main__":
    verify()
    print("Fabric notebook cells passed bronze replay, silver lineage, revised gold totals and conflict checks.")
