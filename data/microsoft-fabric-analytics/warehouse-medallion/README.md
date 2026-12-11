# SQL medallion warehouse releases

Bronze retains immutable delivery batches, including source duplicates and malformed values. Silver normalizes carrier and shipment IDs, rejects conflicting revisions and keeps each shipment's latest valid revision within the batch. Gold publishes shipment counts, on-time counts and late minutes by batch and carrier. Each release is qualified against development data before the same SQL bytes can be promoted to an independently populated production warehouse. The Fabric Data Factory pipeline runs the qualified procedures on subsequent batches. [Microsoft SQL-first architecture](https://learn.microsoft.com/azure/architecture/databases/architecture/dataops-mdw)

## Configure the two environments

1. In separate development and production workspaces on purchased F capacities, use either the [Terraform or Bicep warehouse profile](../warehouse/) with the governed landing container enabled. Use a separate ADLS account, workspace identity and producer group per environment. Create a Fabric Warehouse with the same logical name in each workspace and export each Azure deployment's warehouse contract as `dev.json` and `prod.json`. The deployment identity needs Fabric workspace metadata and SQL DDL/DML privileges in both environments. The production warehouse must be able to read its own ADLS files with workspace identity. [Fabric trusted workspace access](https://learn.microsoft.com/fabric/security/security-trusted-workspace-access)
2. Have each producer place its own immutable delivery CSV into `warehouse-ingest`. The sample [deliveries.csv](deliveries.csv) contains five raw rows, three distinct shipments after deduplication, one on-time shipment and 27 total minutes late. The input is a full snapshot of one independent delivery batch. Use a new batch ID for subsequent snapshots. Obtain all four controls independently from the producer.
3. Install the dependencies from [warehouse/requirements.txt](../warehouse/requirements.txt) and sign in to Azure CLI. Qualify the release against development first and then promote the same checkout against production. The commands below use the same sample file and controls in both environments. Each target reads only its own landed copy.

```sh
python promote.py qualify --development dev.json --warehouse DeliveryDW --dev-batch demo --dev-controls 5 3 1 27 --file deliveries.csv
python promote.py promote --development dev.json --production prod.json --warehouse DeliveryDW --dev-batch demo --dev-controls 5 3 1 27 --prod-batch daily --prod-controls 5 3 1 27 --file deliveries.csv
```

The optional [Azure Pipelines definition](azure-pipelines.yml) runs disconnected acceptance and these ordered deployment stages from the same source revision. Supply your service connection, environment approvals and the variables declared in that file. An unqualified SHA-256, changed raw delivery, incompatible gold view, or failed aggregate check prevents publication. Silver and gold updates, the compatible public view and the release receipt commit atomically. A rejected quality batch remains in bronze for investigation. Previous approved SQL revisions can be promoted from their version-controlled checkout after development qualification and review of the public shape.

4. Create a Fabric Warehouse connection using an identity granted EXECUTE on `gold.ProcessDeliveryBatch` and the needed access through ownership chaining. Generate the pipeline payload for that target and submit it to the workspace's `dataPipelines` endpoint or use its existing owned item's `updateDefinition` operation. Bind the connection to the warehouse in the same workspace. Give report consumers SELECT only on `gold.DeliveryPerformance`. [Fabric data pipeline definition](https://learn.microsoft.com/rest/api/fabric/articles/item-management/definitions/datapipeline-definition) · [Fabric stored procedure activity](https://learn.microsoft.com/en-us/fabric/data-factory/connector-data-warehouse-overview)
5. Land a subsequent file with `python promote.py land --development prod.json --warehouse DeliveryDW --dev-batch next --dev-controls 5 3 1 27 --file next.csv`. For this single-target action the environment and batch options describe the destination. Trigger the published pipeline with the matching `batch`, `raw`, `shipments`, `on_time` and `late_minutes` parameters. Its procedure performs the silver and gold transformations atomically and checks the embedded release hash against the installed release.

```powershell
python pipeline.py --connection-id <production-warehouse-connection-guid> --output pipeline.create.json
az rest --method post --resource https://api.fabric.microsoft.com --uri "https://api.fabric.microsoft.com/v1/workspaces/$workspaceId/dataPipelines" --body '@pipeline.create.json'
```

## Run the acceptance check

```powershell
$env:FIXTURE_SQL_PASSWORD = "T-" + [guid]::NewGuid().ToString("N") + "!a1"
docker compose -p delivery-mdw up --build --abort-on-container-exit --exit-code-from verify
docker compose -p delivery-mdw down -v
```

[The verifier](verify.py) runs both environments on independent Babelfish TDS servers. Development ingests five rows. Production ingests six from its own file and produces four shipments, two on time and 27 late minutes. A type-changing release is rolled back in development and rejected for production. Changed source multiplicity, bad aggregates, malformed fields, conflicting revisions and stale pipeline releases leave previously published gold rows intact. A final batch executes the procedure named in the generated Fabric activity twice. Local inserts stand in for Fabric COPY. Runtime Fabric permissions, workspace identity, OneLake, pipeline scheduling and production-scale contention require live verification. [Fabric transactions](https://learn.microsoft.com/fabric/data-warehouse/transactions)
