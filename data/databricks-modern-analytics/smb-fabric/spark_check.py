"""Exercise the production transformation on a local Delta-enabled Spark session."""
from pathlib import Path
import tempfile
from pyspark.sql import SparkSession
from delta.tables import DeltaTable
from publish import publish

HERE = Path(__file__).resolve().parent
spark = (SparkSession.builder.appName("smb-catalog-publish").master("local[2]")
         .config("spark.sql.extensions", "io.delta.sql.DeltaSparkSessionExtension")
         .config("spark.sql.catalog.spark_catalog", "org.apache.spark.sql.delta.catalog.DeltaCatalog")
         .config("spark.sql.shuffle.partitions", 2).config("spark.sql.adaptive.enabled", False)
         .config("spark.ui.enabled", False).getOrCreate())
spark.sparkContext.setLogLevel("ERROR")
output = "/publication/daily_channel_sales"
shop, web = [str(HERE / "fixtures" / (name + ".csv")) for name in ("shop","web")]
try:
    assert publish(spark, shop, web, output, 2)
    version = DeltaTable.forPath(spark, output).history(1).first()["version"]
    assert not publish(spark, shop, web, output, 2)
    try:
        publish(spark, shop, web, output, 1)
    except ValueError as e:
        assert "Stale" in str(e)
    else:
        raise AssertionError("Stale snapshot replaced a newer publication.")
    with tempfile.TemporaryDirectory() as tmp:
        conflicting = Path(tmp) / "shop.csv"
        conflicting.write_text(Path(shop).read_text() + "\nA1,2,2026-05-01,shop,7,paid\n")
        try:
            publish(spark, str(conflicting), web, output, 3)
        except ValueError as e:
            assert "Conflicting" in str(e)
        else:
            raise AssertionError("A conflicting revision was published.")
    assert DeltaTable.forPath(spark, output).history(1).first()["version"] == version
    print("Spark published and replayed two feeds at Delta version", version)
finally:
    spark.stop()
