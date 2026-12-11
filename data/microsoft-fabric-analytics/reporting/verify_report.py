"""Query the report dataset against the actual Delta tables and verify all RDL field bindings."""
import json
from pathlib import Path
import re
import tempfile
from xml.etree import ElementTree as ET

from pyspark.sql import SparkSession
from medallion import load_batch


def main():
    here = Path(__file__).resolve().parent
    report = ET.parse(here / "OrderReconciliation.rdl")
    ns = {"r": "http://schemas.microsoft.com/sqlserver/reporting/2016/01/reportdefinition"}
    dataset, = report.findall(".//r:DataSet", ns)
    cmd = dataset.findtext("r:Query/r:CommandText", namespaces=ns)
    tablix, = report.findall(".//r:Tablix", ns)
    assert tablix.findtext("r:DataSetName", namespaces=ns) == dataset.get("Name")
    fields = [f.findtext("r:DataField", namespaces=ns) for f in dataset.findall("r:Fields/r:Field", ns)]
    refs = [m.group(1) for node in tablix.findall(".//r:TextRun/r:Value", ns)
            if (m := re.fullmatch(r"=Fields!(\w+)\.Value", node.text))]
    assert refs == fields
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        spark = (SparkSession.builder.master("local[2]").appName("fabric-report-fixture")
                 .config("spark.sql.warehouse.dir", (work / "warehouse").as_uri())
                 .config("spark.sql.extensions", "io.delta.sql.DeltaSparkSessionExtension")
                 .config("spark.sql.catalog.spark_catalog", "org.apache.spark.sql.delta.catalog.DeltaCatalog")
                 .config("spark.sql.shuffle.partitions", "2").config("spark.ui.enabled", "false").getOrCreate())
        try:
            spark.sparkContext.setLogLevel("ERROR")
            spark.sql("CREATE DATABASE dbo")
            spark.catalog.setCurrentDatabase("dbo")
            source = str(here.parent / "greenfield" / "orders-demo.jsonl")
            load_batch(spark, source, "demo-001")
            result = spark.sql(cmd)
            assert result.columns == fields
            actual = [tuple(r) for r in result.collect()]
            assert actual == [("East", 1, 650, 0, 0, 0), ("West", 1, 200, 0, 0, 0)], actual
            print("REPORT_ROWS=" + json.dumps([dict(zip(fields, row)) for row in actual]))
            spark.sql("UPDATE greenfield_region_gold SET net_cents = net_cents + 20, orders = orders + 1 WHERE region = 'East'")
            spark.sql("UPDATE greenfield_orders_silver SET source_batch = 'unmatched' WHERE order_id = 'B'")
            assert [tuple(r) for r in spark.sql(cmd).collect()] == [
                ("East", 2, 670, 1, 20, 0), ("West", 1, 200, 0, 0, 1)]
        finally:
            spark.stop()


if __name__ == "__main__":
    main()
    print("Report totals, missing lineage and variance checks passed.")
