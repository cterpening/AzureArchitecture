# Reconcile a Fabric lakehouse in Power BI

[OrderReconciliation.rdl](OrderReconciliation.rdl) is a paginated Power BI report backed by the lakehouse SQL analytics endpoint. The report follows the [greenfield notebook](../greenfield/README.md) from landed JSON through its bronze, silver and gold Delta tables. For each region, it shows the published order count and net cents, differences from recomputed silver totals, and the count of orders whose latest bronze revision no longer matches silver. [Microsoft’s end-to-end Fabric architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/dataplate2e/data-platform-end-to-end)

## Run the report in a Fabric workspace

1. Run the notebook in a dedicated lakehouse and verify that its SQL analytics endpoint exposes `dbo.greenfield_orders_bronze`, `dbo.greenfield_orders_silver` and `dbo.greenfield_region_gold`. Use the workspace and Fabric capacity set up by the [starter](../README.md). If you use a different lakehouse schema, update all three qualified table names in the report's dataset.
2. Open the RDL in Power BI Report Builder. In the embedded **FabricLakehouse** data source, replace the sample endpoint and database with the SQL connection details copied from your lakehouse. Use your organization's Microsoft Entra connection, keep encryption enabled and test the connection. The report reader needs read access to these three tables for reconciliation. The dataset uses a text query. [Supported connections and authentication](https://learn.microsoft.com/en-us/power-bi/paginated-reports/paginated-reports-data-sources)
3. Preview both regions, then publish the report to the intended Fabric workspace and configure its data-source credentials. Test as an intended report reader. [Publish from Report Builder](https://learn.microsoft.com/en-us/power-bi/paginated-reports/paginated-reports-save-to-power-bi-service)

With the supplied batch the report shows East at 650 cents and West at 200 cents. The two regions each contain one current order. Order variance, cent variance and lineage issues should all be zero. A mismatch in an order's batch, revision, region or net amount appears in the lineage column. A gold-only region stays visible so that a missing source is detectable. Run the report after the notebook completes and after the SQL analytics endpoint synchronizes.

## Reproduce the dataset locally

Build the same Spark/Delta image used by the [lakehouse fixture](../greenfield/README.md), then run the following from the repository root. The fixture creates the three real Delta tables from the source rows, executes the SQL extracted from the report and checks every displayed field. It changes a gold balance and count in the disposable warehouse, then breaks a silver source reference and verifies the report detects both changes.

```powershell
$starter = (Resolve-Path data/microsoft-fabric-analytics).Path
docker run --rm --network none -e SPARK_LOCAL_IP=127.0.0.1 -e PYTHONPATH=/work/greenfield --mount "type=bind,source=$starter,target=/work,readonly" --entrypoint /opt/spark/bin/spark-submit fabric-greenfield-check --master "local[2]" --driver-memory 2g --jars /tmp/taxi-jars/delta-spark.jar,/tmp/taxi-jars/delta-storage.jar /work/reporting/verify_report.py
```

The Fabric SQL endpoint, credentials, publication and viewer permissions require verification in the tenant. This implementation covers the article’s order ingestion, transformation and reporting path. Other ingestion systems, data agents and enterprise governance services remain outside that path.
