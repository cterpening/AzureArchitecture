# Greenfield Fabric lakehouse

Build the batch analytics path of a Fabric lakehouse. A versioned PySpark notebook retains source rows in a bronze Delta table, selects each order’s latest revision in silver and publishes regional order counts and integer-cent totals in gold. Silver keeps the batch ID and revision so an analyst can trace a published order to its raw records. [Microsoft’s greenfield lakehouse architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/greenfield-lakehouse-fabric)

## Create the Fabric items

1. Use the [Terraform capacity option](../terraform/federated-product.tf) or [Bicep capacity deployment](../bicep/main.bicep) in the starter, or use an existing supported Fabric capacity. Assign a dedicated development workspace to that capacity. Creating and running a capacity incurs Azure charges.
2. Build the notebook from this directory with `python build_notebook.py OrdersMedallion.ipynb`. In the following Fabric CLI commands, replace `AnalyticsDemo` with that workspace’s name. Run using an account with permission to create lakehouses and notebooks in it. Use new item names for the first deployment. Review changes to an existing notebook before importing another version. [Fabric CLI item creation](https://microsoft.github.io/fabric-cli/commands/fs/mkdir/) · [Notebook import](https://microsoft.github.io/fabric-cli/commands/fs/import/)
3. Open the imported notebook in Fabric. Add `OrdersLanding` as its default lakehouse and start a session. In the lakehouse explorer, create the `landing` folder under **Files** and upload [orders-demo.jsonl](orders-demo.jsonl). Run all cells. The notebook creates three managed Delta tables in the attached lakehouse’s default schema.

```sh
fab mkdir "AnalyticsDemo.Workspace/OrdersLanding.Lakehouse"
fab import "AnalyticsDemo.Workspace/OrdersMedallion.Notebook" -i OrdersMedallion.ipynb
```

The fixture yields two orders in silver. Gold shows East with one order for 650 cents and West with one for 200 cents. Run the notebook again with the same inputs and confirm bronze still has four rows. Query the three tables in Spark or the lakehouse SQL analytics endpoint once its metadata has synchronized. To trace order A, compare its silver revision and `source_batch` with the matching bronze records.

```sql
SELECT region, orders, net_cents FROM greenfield_region_gold ORDER BY region;
SELECT order_id, revision, source_batch FROM greenfield_orders_silver WHERE order_id = 'A';
SELECT * FROM greenfield_orders_bronze WHERE order_id = 'A' ORDER BY revision;
```

## Load another batch

Upload a complete newline-delimited JSON batch under a new filename. Supply the file path and a new stable `batch` ID in the parameters cell. Use a single active writer to this table set. Reusing an ID with changed rows or giving an order revision conflicting values fails the load. An exact replay preserves the raw rows. Rebuilding silver and gold from bronze allows the same batch to finish after a failure between layers. If a correction changes an order's region, the previous region's total is recomputed. Files and their batch IDs must remain available for replay.

## Local verification

The test runs the generated notebook cells with real Spark SQL and Delta. It checks exact replays, corrected orders moving across regions, row lineage, conflicting source contents and the final totals. Run these PowerShell commands from the repository root. The existing test image builds with pinned Delta dependencies. Its temporary warehouse is removed with the container.

```powershell
docker build -t fabric-greenfield-check data/databricks-delta-lake/taxi-stream
$fixture = (Resolve-Path data/microsoft-fabric-analytics/greenfield).Path
docker run --rm --network none -e SPARK_LOCAL_IP=127.0.0.1 -e PYTHONPATH=/work --mount "type=bind,source=$fixture,target=/work,readonly" --entrypoint /opt/spark/bin/spark-submit fabric-greenfield-check --master "local[2]" --driver-memory 2g --jars /tmp/taxi-jars/delta-spark.jar,/tmp/taxi-jars/delta-storage.jar /work/verify_lakehouse.py
```

Verify workspace capacity assignment, OneLake access, the attached lakehouse, the SQL endpoint results and Spark runtime compatibility in your tenant. The reference article also describes streaming, semantic models and reporting. This starter implements its batch lakehouse path.
