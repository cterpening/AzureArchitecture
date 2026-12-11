# Synapse near real-time inventory from PostgreSQL changes

This profile connects Event Hubs Capture to the starter’s Synapse Spark 3.5 pool through two private ADLS Gen2 containers. Event Hubs writes Avro archives. A bounded Spark Structured Streaming job merges row changes into a Delta table that Synapse serverless SQL can query. Data reaches the query after Capture closes an archive and the Spark job successfully processes it. [Microsoft reference architecture](https://learn.microsoft.com/azure/architecture/example-scenario/data/real-time-lakehouse-data-processing) · [Synapse Spark 3.5 and Delta 3.2](https://learn.microsoft.com/azure/synapse-analytics/spark/apache-spark-35-runtime)

## Configure the source

Use one PostgreSQL inventory relation with a stable text primary key `item_id` and a nonnegative integral `stock`. Configure a Debezium PostgreSQL connector with transaction metadata (`provide.transaction.metadata=true`), JSON values with schemas disabled, and a topic route to the `inventory` event hub. Keep transaction and heartbeat topics separate. Configure the Kafka-compatible producer with Microsoft Entra authentication and the deployed sender identity. Make sure the producer can reach the namespace over the intended network path. The source connector, source database and credential configuration belong to the operator. [Debezium PostgreSQL events](https://debezium.io/documentation/reference/stable/connectors/postgresql.html) · [Event Hubs Kafka authentication](https://learn.microsoft.com/azure/event-hubs/apache-kafka-migration-guide)

Supply a globally available namespace name and the **object IDs** of the two actual service principals. Use the identity that will access ABFS during the scheduled Spark job, and the separate identity that publishes changes. In either Terraform variant, retain the starter’s required parameters and add the following input to your variables file.

```hcl
cdc_capture = {
  namespace             = "replace-with-unique-namespace"
  job_principal_id      = "00000000-0000-0000-0000-000000000001"
  producer_principal_id = "00000000-0000-0000-0000-000000000002"
}
```

The equivalent Bicep input, supported by both entry points, is:

```bicep
param cdcCapture = {
  namespace: 'replace-with-unique-namespace'
  jobPrincipalId: '00000000-0000-0000-0000-000000000001'
  producerPrincipalId: '00000000-0000-0000-0000-000000000002'
}
```

The namespace disables shared-key authentication and public ingress by default. Supply a private endpoint and working DNS for Kafka producers, or explicitly enable `public_ingress` / `publicIngress` if the deployment is intended for public Entra-authenticated traffic. Confirm the Synapse runtime can resolve and reach both ADLS containers. Review the plan or what-if for a Standard namespace, the inventory hub, and the private `cdc-capture` and `cdc-validated` containers. The namespace identity writes only to capture, the producer sends to the inventory hub, and the job identity reads capture and writes validated data. Existing broader role assignments still apply. Role propagation may delay initial capture activation; retry the same deployment after verifying the grants. [Managed identity capture](https://learn.microsoft.com/azure/event-hubs/azure-event-hubs-capture-endpoint-with-managed-identity)

## Run a bounded job

Upload [capture_to_delta.py](capture_to_delta.py) to a location readable by the Spark execution identity. The example assumes an existing `jobs` directory in the workspace filesystem and an authenticated uploader. Generate a source transaction and wait for Capture’s first archive so the input prefix exists. Use the namespace name exactly as it appears in the captured path. Set the Spark job's execution identity in Synapse and verify its storage access before scheduling. An interactive notebook may use a different identity.

```powershell
az storage fs file upload --account-name $storage --file-system synapse --path jobs/capture_to_delta.py --source ./capture_to_delta.py --auth-mode login
$handler = "abfss://synapse@$storage.dfs.core.windows.net/jobs/capture_to_delta.py"
$source = "abfss://cdc-capture@$storage.dfs.core.windows.net/$namespace/inventory"
$validated = "abfss://cdc-validated@$storage.dfs.core.windows.net"
az synapse spark job submit --workspace-name $workspace --spark-pool-name sparkpool --name inventory-cdc `
  --main-definition-file $handler --language PySpark --executors 2 --executor-size Small `
  --arguments $source "$validated/tables/inventory" "$validated/checkpoints/inventory" warehouse public inventory
```

Pass the PostgreSQL database, schema and table names as the last three arguments. Each run drains the currently available archives and stops. Schedule one run at a time with the same source, table and checkpoint. Capture uses a 60-second interval or a 10 MiB size threshold. Measure end-to-end freshness including the job schedule, pool startup and merge duration. [Synapse Spark job submission](https://learn.microsoft.com/cli/azure/synapse/spark/job)

The job processes creates, updates, deletes and initial snapshot reads carrying a database LSN. Empty Kafka tombstones carry no new change. Each key retains the greatest WAL LSN and transaction order, including a deleted row’s last position. Conflicting images at the same position fail the batch. Inspect an invalid envelope or a conflict in the immutable source archive, preserve evidence and recover from a corrected source prefix. Use a separate target and checkpoint for a new source timeline, a schema change or a rebuild. Retain captured archives for the intended replay window.

Run [read_inventory.sql](read_inventory.sql) with `sqlcmd` from a client authorized on the workspace’s serverless SQL endpoint and for data access on `cdc-validated`. The SQL script takes the trusted deployment’s storage account name as the `StorageAccount` SQLCMD variable. The job creates a reader version 1 Delta table. Keep features unsupported by serverless SQL, including deletion vectors and column mapping, disabled. Compare the queried stock with the source after an insert, update and delete. Power BI, dedicated SQL serving pools, Cosmos DB and search indexing are separate downstream paths. [Query Delta files with serverless SQL](https://learn.microsoft.com/azure/synapse-analytics/sql/query-delta-lake-format)

## Verify locally

From this directory run `docker build -t synapse-cdc-test .` and `docker run --rm synapse-cdc-test`. The fixture writes actual Avro files, restarts Spark Structured Streaming, queries the persisted Delta state, replays with a fresh checkpoint, and checks that old updates cannot resurrect a deleted item. One deliberate conflicting event produces a Spark failure in the log that the test asserts. Run `python verify_bicep.py --bicep <path>` to compare both Bicep profiles. Live Kafka production, Capture authorization, Synapse scheduling, serverless SQL and observed latency require an Azure environment.
