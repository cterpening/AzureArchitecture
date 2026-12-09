# Archive recent Cosmos DB records in two Azure Tables

The opt-in workflow keeps recent data in Azure Cosmos DB for NoSQL. One Azure Function copies each observed revision to Table Storage in two different regions. A separate Function retires expired Cosmos items after verifying the exact revision and bytes in both copies. Readers can continue to retrieve the retained rows by tenant and item ID after the source is removed. This implements the article’s storage and expiry path. The serverless source and both Function apps run in one region. The article also depicts a highly available web tier, Front Door, Redis, queues and geo-replicated Cosmos DB. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/databases/idea/minimal-storage-change-feed-replicate-data)

| Resource or input | Purpose |
|---|---|
| `archive-hot` Cosmos container | Holds recently written records partitioned by `/tenantId`. Native TTL is disabled so expiry cannot race replication. |
| `archive-leases` and `archive-scan` | Separate Cosmos containers partitioned by `/id` hold the Functions change-feed leases and the expiry scan cursor. |
| Two StorageV2 accounts | One Standard LRS account in each selected region holds a table named `Archive`. The primary account also holds the Functions host blobs. Each archive row uses tenant ID as `PartitionKey` and immutable item ID as `RowKey`. |
| `replica` and `purger` Function apps | Two system identities share one Linux S1 plan. Each app indexes its own trigger from the same package. The replica has table write access. The purger has table read access and Cosmos data contributor on the hot and scan containers. The producer is granted contributor only on the hot container. |
| Purge activation | The archive starts with its timer disabled. Enable only after confirming both destinations and the retention period. Baseline deployments omit the archive resources. |

## Create, update and delete semantics

The [producer](archive/app/record.py) assigns each new record a UUID. Every update supplies the expected revision and uses the current source ETag. Revisions must strictly increase under the same tenant and item ID. Store application data inside the `payload` JSON object. The producer validates the canonical UTF-8 record fits in a 60 KiB Table binary property. An update resets the configured hot retention period. The CLI defaults to 30 days and accepts an explicit 1–3650-day period.

The replica starts from the beginning when the lease collection has no checkpoints. For a newer revision it uses the Table row’s ETag to conditionally replace that row. It ignores older revisions and verifies content on equal revisions. A failed second write raises an exception. The trigger requests unlimited exponential retries, and repeating the entire batch is safe for records already copied. Malformed or conflicting source data blocks that feed range until repaired. Monitor retry logs and change-feed lag. The latest-version feed can coalesce intermediate updates. The two tables retain the latest observed revision, with no immutable version history or built-in archive expiry. [Cosmos change-feed modes](https://learn.microsoft.com/en-us/azure/cosmos-db/nosql/change-feed-modes) · [Azure Functions retries](https://learn.microsoft.com/en-us/azure/azure-functions/functions-bindings-error-pages)

To record a business deletion, send an update with `--tombstone` and a suitable payload. Both tables then preserve the deletion marker. The latest-version feed does not publish an arbitrary physical source deletion. Reserve physical deletion for the verified expiry path. Privacy erasure, if required, needs a separate process that handles both tables and backup copies.

The five-minute expiry timer scans at most 100 candidates per invocation, using a durable scan key and a fixed cutoff for each pass. It advances past rows awaiting replication and revisits them on the next pass. For each eligible row it reads both regional table endpoints, compares the full canonical bytes and revision, and deletes the Cosmos item with its observed ETag. A concurrent update therefore survives. A service error prevents the cursor from advancing. A restart can replay part of a page, including a previously completed delete. Archive readers use the retained table row directly. Restrict other table writers and prevent independent table deletion during verification. Review this scan rate against the expected backlog before enabling expiry.

## Preview, publish and operate

Use a globally unique Cosmos workload name, an existing producer principal’s Entra object ID and two approved Azure regions for the data. Terraform creates the resource group. Bicep targets an existing group. The deployment principal needs resource creation, Azure RBAC assignment and Cosmos native role-assignment permissions. Both archive accounts disable shared-key access and use public Azure service endpoints. Review regional residency for the second copy. The base Terraform state includes the existing Cosmos account key output. [Terraform entry](terraform/archive.tf) · [Bicep entry](bicep/main.bicep) · [Bicep sample inputs](bicep/archive.bicepparam)

From the starter directory, add the following to a local Terraform variables file. Replace the example object ID and select the workload and region names. Use `terraform -chdir=terraform init` followed by `terraform -chdir=terraform plan -var-file=../your.tfvars`. For Bicep, edit the example inputs and use `az deployment group what-if --resource-group "$RESOURCE_GROUP" --parameters bicep/archive.bicepparam`. Apply the selected implementation to a dedicated group when ready.

```hcl
archive = {
  producer_object_id = "00000000-0000-0000-0000-000000000001"
  secondary_location = "westus2"
  start_purge        = false
}
```

Use the `archive_function_names` Terraform output or Bicep `archiveFunctionNames` output to set `REPLICA_APP` and `PURGER_APP`. Publish [archive/app](archive/app) to both apps with Functions Core Tools v4. With the producer identity signed in, set `COSMOS_ENDPOINT` and `DATABASE` from the base deployment outputs and supply a JSON object in `example.json`. The producer needs only Cosmos access.

```bash
cd archive/app
func azure functionapp publish "$REPLICA_APP" --python --build remote
func azure functionapp publish "$PURGER_APP" --python --build remote
python -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python record.py demo example.json --retain-days 30
python record.py demo example.json --item "$ITEM_ID" --expected-revision 1 --retain-days 30
```

Verify the row under partition `demo` and the printed item ID in **both** tables. Decode the `Document` binary as UTF-8 JSON and compare `Revision` to the source. Then set Terraform `archive.start_purge` or Bicep `archive.startPurge` to true and review the update. To suspend expiry while investigating a discrepancy, return it to false. Leave the source and leases in place while recovering a failed replica. Resetting the replica leases can replay remaining source records, but a physically purged item requires a surviving archive copy or backup to recover. The starter does not automatically rebuild a lost destination from the other table.

The S1 plan incurs charges while provisioned. Additional costs include Cosmos serverless reads, writes and storage, two regional Table copies, host Storage transactions, cross-region transfer and optional Terraform diagnostic log ingestion. Estimate against the selected regions. Before teardown, disable purge, stop producers and save any archive or source data that must be retained. Terraform can preview a destroy using the same inputs. For Bicep, remove the dedicated test group when its data is disposable. Omitting the archive from a later incremental deployment leaves its existing resources in Azure. [Cosmos DB pricing](https://azure.microsoft.com/pricing/details/cosmos-db/) · [Table Storage pricing](https://azure.microsoft.com/pricing/details/storage/tables/) · [App Service pricing](https://azure.microsoft.com/pricing/details/app-service/linux/)

## Reproduce the local checks

Use a disposable Python environment, Bicep CLI with snapshot support, Terraform 1.7 or later for native tests, and Docker Compose. The compose project binds three ports on loopback. The two Azurite accounts use the test-only key declared in the local fixture. Run these commands from the starter directory. [Emulator definitions](archive/tests/compose.yaml) · [Application tests](archive/tests/test_archive.py)

```bash
terraform -chdir=terraform init -backend=false && terraform -chdir=terraform validate && terraform -chdir=terraform test
python bicep/tests/validate.py
python -m pip install -r archive/app/requirements.txt
docker compose -p cosmos-archive-test -f archive/tests/compose.yaml up -d --wait
ARCHIVE_TEST_PORTS=57881,57882,57883 python -m unittest discover -s archive/tests -v
docker compose -p cosmos-archive-test -f archive/tests/compose.yaml down -v
```

The December 9 run exercised the real Python Cosmos SDK 4.17.1 against the Linux vNext emulator and Tables SDK 12.7.0 against two Azurite 3.35.0 instances. Five emulator tests covered the actual feed, table writes, copy failure and replay, stale revisions, retained tombstones, ETag protection, matching-content checks and resumable expiry. Two unit tests checked record validation and trigger registration. Terraform 1.13.5 and Bicep 0.49.2 verified the optional resources, roles and configuration. Azure-hosted lease checkpointing, Entra data access, regional availability and production throughput require a deployment.
