# SMB channel sales across Azure Databricks and Fabric

Two sales systems export complete order histories. The existing Azure Databricks workspace publishes a single Delta table with daily totals. A Fabric mirrored Azure Databricks catalog exposes that table to its SQL analytics endpoint. The consumer reconciles totals against figures supplied independently by the business. This implements the cross-platform reporting path in the [Microsoft SMB data platform architecture](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/small-medium-modern-data-platform).

## Deploy the publication

Use the native or AVM Terraform or Bicep entry point in the parent starter. Keep a Unity Catalog-enabled workspace and a Fabric capacity-backed workspace in the same tenant. Create Fabric cloud connections for Azure Databricks and ADLS Gen2. Obtain their connection IDs and the service principal object ID used by the **ADLS connection**. The Databricks connection identity can differ.

Set the optional Terraform input as follows. Bicep uses `fabricCatalog` with `catalogName`, `workspaceId`, `storageReaderObjectId`, `databricksWorkspaceConnectionId` and `storageConnectionId`.

```hcl
fabric_catalog = {
  catalog_name             = "smb_retail"
  workspace_id             = "<Fabric workspace GUID>"
  storage_reader_object_id = "<ADLS connection principal GUID>"
  databricks_connection_id = "<Fabric Databricks connection GUID>"
  storage_connection_id    = "<Fabric ADLS connection GUID>"
}
```

Export the resulting `fabric_catalog_contract` or Bicep `fabricCatalogContract` value as JSON. Enabling this input creates a private `smb-reporting` container on the starter's HNS account and a dedicated managed-identity Access Connector. The Databricks identity holds Storage Blob Delegator on the account and Storage Blob Data Contributor on this container. The Fabric storage connection identity holds Storage Blob Data Reader on this container. File contents include only published aggregates. On a firewall-protected account, authorize the Fabric **workspace identity** through a workspace resource-instance rule and provide Databricks compute and its Access Connector the required network route. [Azure Databricks managed identity access](https://learn.microsoft.com/en-us/azure/databricks/connect/unity-catalog/cloud-storage/azure-managed-identities) · [Fabric mirroring prerequisites and firewall configuration](https://learn.microsoft.com/en-us/fabric/mirroring/azure-databricks-tutorial)

Register a Unity Catalog Azure managed identity storage credential using `accessConnectorId`. Create an external location at `storageRoot` with that credential and disable automatic file events for this batch workload. Create or select the catalog named in the contract and its `reporting` schema. The job identity needs read access to its two private source paths, read/write files and create external table on the publication location, use catalog/schema, and create table in the reporting schema. Set up separate staged CSV paths for the two complete snapshots, for example from existing Azure Data Factory pipeline outputs. [Connect ADLS to Unity Catalog](https://learn.microsoft.com/en-us/azure/databricks/getting-started/starter-journey/access-your-data/cloud-object-storage/azure)

## Produce and consume

Configure a Databricks Python script task for [publish.py](publish.py) on Unity Catalog-enabled compute. Pass the two completed source snapshot paths, the contract's storage root and catalog, and an increasing source snapshot sequence. Example arguments follow.

```sh
--shop /Volumes/smb_retail/staging/input/042/shop.csv --web /Volumes/smb_retail/staging/input/042/web.csv --snapshot 42 --catalog smb_retail --storage-root abfss://smb-reporting@stdbxdev.dfs.core.windows.net/
```

Each snapshot must contain complete committed history for both channels. Reconcile the source exports before submission and serialize this publisher for the table. An order's identity is its channel and order ID. The highest source revision wins. A void removes the order from reporting. Identical deliveries collapse, while conflicting records at one revision fail. The publisher stores the input sequence in the Delta commit metadata. Repeating the same sequence and result leaves the version unchanged. Older sequences, competing results at one sequence, incompatible existing tables, and missing feeds fail. Keep this table under exclusive job ownership and retain its Delta history.

Enable external data access on the Unity Catalog metastore. Grant the Fabric Databricks connection identity `USE CATALOG`, `USE SCHEMA`, `EXTERNAL USE SCHEMA` on the selected reporting schema as appropriate, and `SELECT` on `reporting.daily_channel_sales`. The Fabric caller needs workspace Contributor for initial creation, permission to use both Fabric connections, permission to read the mirror definition and SQL read access. Grant consumer access to the Fabric item using the workspace's security model. The dedicated storage connection also needs access to the published data. [Fabric mirrored Unity Catalog tutorial](https://learn.microsoft.com/en-us/fabric/mirroring/azure-databricks-tutorial)

From this directory, install the sibling Fabric warehouse client's requirements and invoke [mirror.py](mirror.py) with your exported contract. Its first run can create the mirror via the Fabric REST API. A repeat verifies the existing definition. The definition selects exactly the reporting table and its two connections. The program waits for metadata synchronization, validates the SQL endpoint host and schema, executes [report.sql](report.sql) through TLS-authenticated TDS, and compares the results with your independently supplied JSON controls in channel order.

```sh
python -m pip install -r ../../microsoft-fabric-analytics/warehouse/requirements.txt
python mirror.py fabric-contract.json --item SMBChannelSales --create --expected fixtures/expected.json
```

The example controls match the supplied CSV fixtures. Provide your own controls for production data. Fabric catalog mirroring is a preview API. An existing item with a wider table selection or mismatched source fails verification. [Fabric mirrored catalog definition](https://learn.microsoft.com/en-us/rest/api/fabric/articles/item-management/definitions/mirrored-azuredatabricks-unitycatalog-definition) · [Create a mirrored Azure Databricks catalog](https://learn.microsoft.com/en-us/rest/api/fabric/mirroredazuredatabrickscatalog/items/create-mirrored-azure-databricks-catalog)

## Boundary schema

| Column | Delta type | Fabric SQL type | Meaning |
| --- | --- | --- | --- |
| `business_day` | DATE | date | Sales business day |
| `channel` | STRING | varchar | Shop or web |
| `order_count` | BIGINT | bigint | Latest paid orders |
| `net_cents` | BIGINT | bigint | Sum in integer cents |

## Verify locally

Run `python verify.py` with Docker Compose. The real Spark/Delta writer processes the two source histories, repeats the same sequence and rejects a stale sequence and a conflicting revision. A separate read-only process opens the actual Spark transaction log using delta-rs, verifies the Arrow schema and queries the referenced Parquet data with DuckDB. It loads those independently read rows into a disposable Babelfish SQL endpoint and runs the same TDS consumer and SQL query used in Fabric.

The four daily rows contain **five paid orders worth 5,450 cents**. Shop contributes two orders and 3,350 cents. Web contributes three and 2,100 cents. Replaying the snapshot preserves Delta version 0. The fixture includes a correction, a duplicate, a void and an order ID used in both channels.

Run `python -m unittest test_mirror` for the Fabric API lifecycle, paging, definition-drift and SQL control tests. Run `python check_profile.py --bicep <path-to-bicep>` for four native/AVM Bicep snapshots, or `terraform test` in each Terraform variant. A paid Databricks workspace and Fabric tenant are required to validate real metastore permissions, metadata synchronization, ADLS firewall policy and the serving identity. Power BI report authoring, hot streaming and Dynamics integration are additional paths in the reference architecture.
