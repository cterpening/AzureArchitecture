# Finance snapshots with Data Factory and Databricks

The optional `FinanceLandingZoneBaseline` pipeline extracts a closed SQL Server batch through a self-hosted integration runtime. A Databricks notebook retains the raw rows in bronze Delta, selects the latest transaction revision for silver and aggregates integer cents by account in gold. Azure SQL publishes one validated snapshot per business date. Reports can select any published date. [Azure Data Factory baseline architecture in a landing zone](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/azure-data-factory-on-azure-landing-zones-baseline)

## Prepare the landing zone

1. Provide a SQL Server source, a Key Vault, a Databricks workspace and cluster with Delta support, and an Azure SQL serving database. Use the hub and spoke network, private DNS, routes and firewalls approved for the workload. The self-hosted runtime host needs TLS connectivity to SQL Server, the factory and the raw filesystem. The Azure integration runtime must reach the serving SQL database, the curated filesystem and the Databricks control plane. Databricks compute must reach storage. Set `cloudRuntime` to an existing Azure runtime with the necessary private connectivity and approved endpoints. Omitting it selects `AutoResolveIntegrationRuntime`. [Integration runtimes](https://learn.microsoft.com/en-us/azure/data-factory/concepts-integration-runtime)
2. Create the source export contract in a dedicated source database or adapt the procedure to an existing feed. The source owner writes the ledger rows, records their expected count and closes the batch in one transaction. A closed batch must remain immutable. Give the ingestion SQL login `EXECUTE` on `dbo.ReadFinanceBatch`, store its password in Key Vault, and give the factory identity permission to get that secret. The linked service checks the SQL Server certificate. [Source schema](source.sql) · [SQL Server connector](https://learn.microsoft.com/en-us/azure/data-factory/connector-sql-server)
3. Import the Python source as a Databricks notebook at the configured absolute workspace path. The factory uses managed identity to call the workspace. Grant the identity workspace access, permission to run the notebook and permission to attach to the selected cluster. Configure the job's effective identity and Unity Catalog external locations to read `raw/finance/landing`, write `raw/finance/bronze`, and read and write `curated/finance`. The cluster must support path-based Delta operations on those locations. [Notebook source](finance.py) · [Databricks compute linked service](https://learn.microsoft.com/en-us/azure/data-factory/compute-linked-services#azure-databricks-compute-environment)
4. Install the serving tables and stored procedure in an empty namespace using a SQL client that understands `GO`. In the serving database, create a contained user for the factory's managed identity. The copy activity upserts on the run ID and account using a temporary staging table. The publication procedure checks the staged group count, transaction count and sum of cents in one transaction. Grant reporting identities `SELECT` on `dbo.FinanceAccountSnapshot`. [Serving schema](serving.sql) · [Azure SQL upsert settings](https://learn.microsoft.com/en-us/azure/data-factory/connector-azure-sql-database)

```sql
CREATE USER [your-data-factory-name] FROM EXTERNAL PROVIDER;
GRANT SELECT, INSERT, UPDATE ON dbo.FinanceGoldStage TO [your-data-factory-name];
GRANT EXECUTE ON dbo.PublishFinanceBatch TO [your-data-factory-name];
```

## Deploy and run

Use one native entry point from the parent starter directory. Populate a local copy of the example with your resource names, endpoints and Key Vault secret **name**. The starter grants the factory identity Storage Blob Data Contributor on the raw container and Storage Blob Data Reader on the curated container. The deployer needs permission to assign those roles. The original starter also deploys its Synapse workspace and requires its secure administrator password. [Configuration example](config.example.json) · [Parent starter](../README.md)

- **Terraform.** Supply the object as `finance_baseline` in a `.tfvars` file, set `ARM_SUBSCRIPTION_ID` and supply `sql_admin_password` through your secret store. Run `terraform -chdir=terraform init` and save and review the plan. Terraform manages the ADF child resources in one incremental ARM deployment.
- **Bicep.** Supply the same object as `financeBaseline` to `bicep/main.bicep` and use a secure parameter reference for `sqlAdministratorLoginPassword`. Preview a resource-group deployment with `az deployment group what-if`. The ADF entity names in the deployment are reserved for this integration. [Shared factory resources](factory.json)
- **Runtime.** Register a supported Windows node with `FinanceSourceRuntime` from ADF Studio. Install a supported 64-bit Java runtime for Parquet serialization and validate the TLS certificate chain. Register another node if the deployment requires SHIR availability during host maintenance. The host, its registration keys and its recovery configuration belong to the landing-zone operator. [Self-hosted runtime setup](https://learn.microsoft.com/en-us/azure/data-factory/create-self-hosted-integration-runtime) · [Parquet prerequisites](https://learn.microsoft.com/en-us/azure/data-factory/format-parquet#using-self-hosted-integration-runtime)

Once the source owner closes a batch, start a run in the target factory.

```sh
az datafactory pipeline create-run --resource-group "$RESOURCE_GROUP" --factory-name "$FACTORY" \
  --name FinanceLandingZoneBaseline --parameters '{"batchDate":"2026-01-15"}'
```

Compare `ExtractClosedBatch.output.rowsRead` with the bronze count. Inspect the silver and gold counts returned by `BuildDeltaLayers`, then check `dbo.FinancePublication` and `dbo.FinanceAccountSnapshot` for the business date. An activity retry reuses the run ID and reads its committed bronze snapshot. A new run keeps a separate raw extraction. SQL accepts the same published result on replay and rejects a conflicting one. Keep the SQL stage rows for the retry window, then remove records for completed runs according to the target's retention policy. Agree separately on ADLS retention for landing files, Delta history and exports. Validate the recovery window, batch duration, repeat runs and reporting access with representative data.

## Run the local workload check

From the repository root, use Docker with Linux containers and Python 3.11+. The existing Spark fixture image supplies Spark and the pinned Delta jars. The test starts an isolated, loopback-only Babelfish TDS database, extracts a closed fixture through the shipped source procedure, executes the notebook on local Spark/Delta and passes its exported Parquet totals to the shipped SQL publication procedure. The five source rows include a correction and a duplicate. They produce three silver transactions, two gold accounts and 920 cents. The fixture also checks empty batches, conflicts, replay and rollback after a failed reconciliation. Azure runtime registration, identity permissions, networking and the hosted ADF copy activities need a target environment.

```sh
docker build -t azarch-finance-spark:local data/databricks-delta-lake/taxi-stream
python -m pip install python-tds==1.17.1
python data/etl-data-factory-synapse/finance-baseline/tests/test_flow.py
```
