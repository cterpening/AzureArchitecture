# Mirror MongoDB Atlas changes into Microsoft Fabric

This optional Container Apps job publishes one MongoDB collection into the landing zone of a Fabric open mirrored database. It copies existing documents, then reads inserts, updates, replacements and deletes through a change stream. The Azure host runs bounded batches on a schedule. Microsoft’s reference uses an always-running App Service process. [Architecture Center scenario](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/analytics/sync-mongodb-atlas-fabric-analytics) · [Worker](mirror.py)

## What reaches Fabric

Each Parquet file contains `source_id`, `document_json` and the final `__rowMarker__` column. The key is the string form of the MongoDB ObjectId. The payload uses canonical BSON Extended JSON, preserving nested structures and BSON types in a stable string column. Consumers can project analytical columns downstream. An upsert carries the complete document and a delete carries its key. The writer declares the key in `_metadata.json` and creates consecutively numbered, 20-digit files. Fabric owns ingestion into Delta and its SQL endpoint. [Landing-zone protocol](https://learn.microsoft.com/en-us/fabric/mirroring/open-mirroring-landing-zone-format) · [OneLake Blob API](https://learn.microsoft.com/en-us/fabric/onelake/onelake-apis-in-action)

## Prepare an environment

1. Select a MongoDB replica set supporting change streams and document post-images. Connect using its replica-set endpoint. The worker checks the topology before each run because the mirror uses `_id` as its sole key and MongoDB permits duplicate `_id` values across shards under some shard keys. [MongoDB key uniqueness](https://www.mongodb.com/docs/manual/tutorial/maintain-uniqueness-in-sharded-clusters/) Use a regular collection with ObjectId keys. Enable `changeStreamPreAndPostImages` on it. Grant the job identity read/change-stream access to this collection, permission to inspect collection options, and read/write access to the separate `__fabric_mirror_state` collection in that database. The checkpoint can contain one pending data batch. Limit access and include it in your database backup policy. Size oplog and post-image retention for the entire initial load and any outage. [MongoDB change streams](https://www.mongodb.com/docs/manual/changeStreams/)
2. In the permitted Fabric workspace, create and start an **open mirrored database**. Obtain its workspace and item GUIDs. Pick a new, dedicated table name. The worker uses the public-cloud OneLake Blob endpoint. Grant the user-assigned managed identity write access to this item, confirm the tenant permits the identity and verify the intended regional network path. One writer owns each table. [Fabric open mirroring tutorial](https://learn.microsoft.com/en-us/fabric/mirroring/open-mirroring-tutorial) · [OneLake endpoints](https://learn.microsoft.com/en-us/fabric/onelake/onelake-access-api)
3. Put the TLS-enabled MongoDB URI in Key Vault. Give the job's existing user-assigned identity read access to that secret and pull access to the Azure Container Registry repository. The sample accepts the secret URI and the identity's ARM resource ID and client ID. Keep the DB credentials in the vault. Ensure the job can reach Atlas, the vault, the registry and OneLake. Where policy calls for private connectivity, supply a suitably networked Container Apps environment or adapt this starter’s environment before deploying.
4. Build from this directory and push the image to your own registry. For example, use `az acr build --registry <registry> --image atlas-mirror:<release> .`. Obtain the published manifest digest and supply `<registry>.azurecr.io/atlas-mirror@sha256:<digest>`. Copy and edit the examples for [Terraform](../../terraform/terraform.tfvars.example) or [Bicep](../../bicep/atlas-example.bicepparam). They use illustrative resource IDs.

From the starter root, use one infrastructure owner. Terraform prepares its own resource group. Bicep targets an existing resource group.

```powershell
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan -var-file=../mirror.tfvars
az deployment group what-if --resource-group <group> --parameters bicep/mirror.bicepparam
```

Adding the settings creates a separate scheduled job alongside the starter's manual job. The default schedule runs every five minutes. Each execution produces up to 20 files of at most 128 rows each. Backlog, retry time and available Fabric capacity affect freshness. The example accepts individual documents up to 4 MiB after conversion to JSON. Size the schedule, job timeout and source retention against measured write rates. Costs include Atlas reads and post-images, container executions, registry storage, Fabric capacity and storage, and any diagnostics or network transfer.

## Recovery and acceptance

Before the first page, the worker captures a majority-read timestamp and an upper bound on source IDs. It resumes changes from that timestamp after the initial pages. An event at the boundary can reappear as an upsert. MongoDB stores the exact pending Parquet bytes and resume position before the upload. The worker advances the sequence and cursor only after the upload succeeds or an existing file exactly matches. A different file at that sequence stops the job. Source renames, unsupported keys, lost change-stream history and missing post-images also require investigation.

Overlapping executions cannot take another writer’s checkpoint. An abrupt process kill can leave `owner` set. Stop the schedule and verify that **every execution of the previous writer has exited** before clearing that single checkpoint's recorded owner with a conditional update matching its exact `_id` and old owner. Leave its pending bytes, cursor and sequence intact, then restart. Following a lost checkpoint or expired history, rebaseline to a **new** Fabric table after reconciling the source. Deleting an existing table directory can drop the mirrored table. The job leaves managed data and recovery decisions with the operator.

Run a live acceptance test with a dedicated collection. Insert a record, update it, replace it and then delete it. At each step, query the mirrored table by `source_id` and record the observed delay. Verify private connectivity, Fabric ingestion, identity grants and acceptable costs in your own environment. For cleanup, stop executions first. Terraform previews removal of the optional job when the settings are cleared. With incremental Bicep, explicitly remove the dedicated scheduled job. Keep the original table and checkpoint for the retention period agreed with the data owner.

## Local verification

Run these commands from this example with Docker Compose and Linux containers. Use a unique project name for independent runs. The smoke suite starts a MongoDB replica set with post-images and an Azurite Blob endpoint on an isolated Docker network. It creates random fixture databases and containers. The test includes changes made during the initial scan, ordered Parquet readback, replay after an upload, conflicting files and ownership checks.

```powershell
docker compose -p atlas-mirror-check -f tests/compose.yaml run --build --rm check
docker compose -p atlas-mirror-check -f tests/compose.yaml down -v
```

From the starter root, run `terraform -chdir=terraform test` after backend-disabled initialization and `python bicep/tests/validate.py --bicep bicep`. The local application run exercises the MongoDB change stream, PyArrow and the Azure Blob SDK. Actual Fabric ingestion and Azure identity issuance require a target deployment.
