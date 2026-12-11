# Regional recovery for a Fabric retail warehouse

Recover the [retail warehouse](../warehouse/) in a second Fabric workspace after loss of the primary. This example implements the warehouse and customer-managed configuration portion of the [Azure data platform disaster recovery architecture](https://learn.microsoft.com/en-us/azure/architecture/data-guide/disaster-recovery/dr-for-azure-data-platform-architecture). Microsoft's [scenario details](https://learn.microsoft.com/en-us/azure/architecture/data-guide/disaster-recovery/dr-for-azure-data-platform-scenario-details) describe redeploying the schema and reingesting data across regions and workspaces.

## Prepare the secondary region

1. Deploy a separate instance of this starter in another supported Azure region, using a distinct storage account, Terraform state or Bicep deployment, Fabric workspace and capacity. Confirm the actual capacity locations in Fabric. Prepare a fresh standby Warehouse item with restricted access. Keep writers, consumers and other recovery jobs off that item until acceptance completes. See [Fabric experience-specific disaster recovery](https://learn.microsoft.com/en-us/fabric/security/experience-specific-guidance).
2. Set the normal `federated_product` fields on the secondary instance. Add `recovery_archive = { writer_object_id = "<capture-principal-guid>", reader_object_id = "<recovery-principal-guid>", retention_days = 35 }` in either Terraform variant. Use `federatedProduct.recoveryArchive` with `writerObjectId`, `readerObjectId` and `retentionDays` in either Bicep variant. Choose retention from the recovery objective. Keep each workload identity's credentials in its authorized job.
3. Both jobs need network access to the secondary account through the allowed publisher subnet with a Storage service endpoint. Each needs Fabric API access to inspect its own workspace identity and read its own Warehouse metadata. Grant the capture identity source SQL SELECT on the control row, fact, dimension and receipt tables plus VIEW DEFINITION on the two modules. Grant the recovery identity DDL and DML permissions on the dedicated standby warehouse. The archive writer has Storage Blob Data Contributor and the recovery identity has Storage Blob Data Reader at the `recovery-checkpoints` container.
4. Export the primary `warehouse_contract` and secondary `recovery_contract` output values as JSON. In Bicep the names are `warehouseContract` and `recoveryContract`. Save them and the pinned recovery code release somewhere reachable during a primary-region outage. The sample CLI supports public Azure endpoints.

The secondary account denies public anonymous blob access and requires Entra authorization. Its archive container has a time-based retention policy. The initial policy is unlocked so an authorized storage administrator can adjust it. A locked policy is irreversible during its retention interval. Evaluate and separately authorize any lock and test expiry and cleanup against your retention requirements. [Azure container-level retention policies](https://learn.microsoft.com/en-us/azure/storage/blobs/immutable-container-level-worm-policies)

## Capture and restore

Install the [Python dependencies](requirements.txt) in the job environments. The CLI uses `DefaultAzureCredential`. Run capture on a schedule that meets the permitted data-loss window. Use a unique ticket path for each successful run.

```sh
python -m pip install -r requirements.txt
python checkpoint.py capture --archive secondary-archive.json --source-contract primary-warehouse.json --source-region eastus2 --warehouse RetailPrimary --ticket approved-retail-001.json
```

A snapshot reads the source's committed load revision, batch receipts, products, sales and the two deployed SQL module definitions. It reconciles natural keys, foreign-key references, row counts and monetary totals per batch. It stores data and configuration as separate blobs, verifies both, then publishes their SHA-256 manifest. Preserve the returned ticket through a trusted secondary approval channel with write permission separate from archive access. The ticket pins the manifest digest and identifies the source workspace, warehouse, region and revision. Keep the matching baseline table-schema code with the ticket. Schema, role, capacity, network and application changes outside this starter need their own versioned recovery artifacts.

During an outage, select the latest **approved, complete** ticket within retention. On the standby job, run the following command with only the secondary contract and the trusted ticket.

```sh
python checkpoint.py restore --archive secondary-archive.json --warehouse RetailSecondary --ticket approved-retail-001.json
```

Restore verifies all three blob digests and source controls before writing. It installs the baseline tables and recovered SQL definitions, commits data and its watermark as a unit, and checks target rows, definitions and revision. The same ticket can resume an empty standby after a configuration-stage failure or verify an identical populated target. A differently populated target fails closed. The capture and recovery jobs hold the snapshot in memory, suitable for this bounded retail starter. For larger archives, use partitioned exports and manifests, retain a common snapshot and exercise representative volumes against your RTO.

Before routing consumers, run `SELECT category,sale_lines,units,gross_cents FROM dbo.RetailCategorySales ORDER BY category` on the standby, compare the category totals with an independently recorded business control and check the returned revision against the last known primary revision. Point reporting connections at the validated secondary Warehouse item. Restore role grants and exercise the actual client as its production identity. Reconcile and replay newer committed source batches from their authoritative inputs if available. Fence writes on the old primary before switching writers. Measure outage-to-serving time in a tenant rehearsal, including available capacity, networking, item provisioning, identity access, cutover and missed data.

## Local acceptance

From this directory run `python verify.py` with Docker Compose. It launches independent Babelfish TDS databases and an Azurite Blob service. The primary receives four facts and an independently modified reporting view. After publishing revision 1, the primary commits revision 2 with a fifth fact. The drill takes the primary offline and a recovery client isolated from the primary network restores revision 1. The actual restored view returns Hardware at 350 cents and Tools at 5,400 cents, carrying its deployed `regional-v2` marker. A fresh process replays the restore, rejects an incomplete manifest and modified configuration, runs a new load on the recovered procedure and verifies that an older ticket cannot overwrite it.

The drill prints measured database recovery seconds, outage-to-verified-report seconds, source and recovered watermarks, recovered cents, and duplicate count. Azurite exercises blob transfers and integrity. Validate Azure retention and RBAC enforcement, Fabric T-SQL, workspace permissions and consumer rerouting in the two real regions before assigning a production RPO or RTO. No live capacity or regional outage is required to run this drill.

`python check_archive.py --bicep <path-to-bicep>` checks enabled and disabled Bicep resource snapshots in both variants. Run `terraform test` in the [native](../terraform/tests/) and [AVM](../AVM_Terraform/tests/) roots for the corresponding recovery plans.
