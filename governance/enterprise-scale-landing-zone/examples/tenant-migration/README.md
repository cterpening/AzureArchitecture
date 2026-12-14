# Rehearse a cross-tenant workload migration

Move a disposable App Service workload and one private blob through the source, temporary sidecar and destination subscriptions. The same application code runs under a fresh system-assigned identity in each workload tenant. The pilot records which directory object owns data access, proves the destination can read and transform the copied data, then switches its client route. Rollback returns that client to the source after a fresh authorization and data check. [Architecture Center scenario](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/migrate-cloud-workloads-across-security-tenants)

## Prepare the boundaries

Use two permitted Microsoft Entra tenants, three disposable subscriptions as described above, an existing resource group in each subscription and a Log Analytics workspace accessible to each deployment. The sidecar must be eligible for directory transfer under its billing agreement. Keep it dedicated to this pilot. Identify a security group in each tenant for data ownership and a deployment identity authorized to create the pilot resources and scoped role assignments. Confirm that the operator is a member of the local pilot group. Inventory also needs ARM resource and role-assignment reads and Microsoft Graph group read permission. Sign in through distinct Azure CLI configuration directories for source and destination. Register Microsoft.Web, Microsoft.Storage, Microsoft.Authorization and Microsoft.Insights where applicable.

The migration maps the workload team to **Storage Blob Data Contributor** on the `pilot` container and the web application's system identity to **Storage Blob Data Reader** on that same container. These are data-owner duties for this pilot. Subscription administration stays with the relevant platform teams. The comparison stops on changed tenants, unexpected or conditional direct grants and inherited grants for either mapped principal. A group selected for other duties may already have inherited assignments. Choose dedicated pilot groups, reconcile any discrepancies, and inventory broader group membership, deny assignments and service-specific ACLs independently before extending the pattern. [Azure role definitions](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/storage)

## Deploy the disposable sites

Use [Terraform](terraform/main.tf) or [Bicep](bicep/main.bicep) for each deployment. Run the source and destination with `host_workload` or `hostWorkload` enabled. Deploy the sidecar in the **source** tenant with that option false. Select unique lower-case alphanumeric site suffixes, a directory-local group object ID and the operator's public IPv4 egress CIDR. The native resources enforce container-only RBAC, disable shared keys and anonymous blobs, and publish storage access logs to the supplied workspace. The Linux apps require HTTPS, limit application and publishing access to the operator's network, disable basic publishing authentication and log HTTP traffic. Storage access uses the public Azure Storage endpoint with Entra authorization. Configure private DNS and endpoints separately if your tenant requires them.

For Terraform, set `subscription`, `expected_tenant`, `resource_group`, `site_name`, `owner_group_id`, `workspace_id`, `operator_cidr`, `owner` and `cost_center`. Use a separate backend key for each of the three physical sites. Review and apply each plan. Save the resulting `terraform output -json pilot` into `source.json`, `destination.json` and `sidecar.json` in a private operator directory.

For Bicep, use the corresponding `expectedTenant`, `siteName`, `ownerGroupId`, `workspaceId`, `operatorCidr`, `owner`, `costCenter` and `hostWorkload` parameters. Check `az account show`, run a group deployment what-if, then create the deployment in the intended resource group. Save `az deployment group show -g <group> -n <deployment> --query properties.outputs.pilot.value -o json` for each site.

Zip [app.py](app.py) at the archive root and deploy it to both web apps. The app uses the App Service identity endpoint to request a Storage token and returns a checksum, count and sum of the source measurements with a unique caller challenge. No application secrets or third-party packages are required. Run the following in PowerShell with the appropriate tenant's CLI cache, subscription, group and web app for each invocation. [App Service managed identities](https://learn.microsoft.com/en-us/azure/app-service/overview-managed-identity) · [ZIP deployment](https://learn.microsoft.com/en-us/azure/app-service/deploy-zip)

```powershell
Compress-Archive -Path ./app.py -DestinationPath "$work/app.zip" -Force
az webapp deploy --subscription $subscription -g $group -n $webApp --src-path "$work/app.zip" --type zip
```

Create `pilot.json` **only on the source** by uploading [sample.json](sample.json). Use the operator's source login after its new RBAC assignment has propagated.

```powershell
az storage blob upload --auth-mode login --account-name $sourceStorage --container-name pilot --name pilot.json --file ./sample.json --overwrite false --subscription $sourceSubscription
```

## Stage, transfer and verify

Build a private topology from the native outputs. The future sidecar keeps its physical IDs and blob address while its owner changes. Keep the same topology and SQLite journal throughout the pilot. The journal contains the item digest and client route, and must be accessible to the authorized migration operator.

```powershell
$source = Get-Content -Raw "$work/source.json" | ConvertFrom-Json -AsHashtable
$dest = Get-Content -Raw "$work/destination.json" | ConvertFrom-Json -AsHashtable
$stage = Get-Content -Raw "$work/sidecar.json" | ConvertFrom-Json -AsHashtable
$source.cliConfig = $sourceCliDir
$stage.cliConfig = $sourceCliDir
$dest.cliConfig = $destCliDir
$after = @{} + $stage
$after.tenant = $dest.tenant
$after.ownerGroup = $dest.ownerGroup
$after.cliConfig = $destCliDir
@{source=$source; destination=$dest; sidecarBefore=$stage; sidecarAfter=$after} | ConvertTo-Json -Depth 6 | Set-Content "$work/topology.json"
$pilotArgs = @("$work/topology.json", '--journal', "$work/pilot.sqlite")
python migrate.py inventory @pilotArgs
python migrate.py stage @pilotArgs
python migrate.py client @pilotArgs
```

`stage` inventories the source and sidecar, checks the live application, copies the blob with a create-only precondition and reads it back. A repeated copy succeeds only when the content matches exactly. Keep the disposable source data stable until rollback acceptance. The owner mapping and role IDs in the inventory are suitable evidence to retain with the change record.

Have the authorized billing and directory administrators transfer **only the pilot sidecar subscription** after reviewing dependencies and backup recovery. Changing directory removes existing Azure role assignments and breaks identity-bound dependencies. Azure's transfer operation has its own permissions, irreversible effects and tenant restrictions. The pilot executes no subscription transfers or deletions. [Azure subscription directory transfer](https://learn.microsoft.com/en-us/azure/role-based-access-control/transfer-subscription)

After the destination tenant sees the sidecar, grant the destination deployment team its scoped access and reconcile the **storage-only** sidecar with the new tenant ID, new owner group ID, and destination-accessible diagnostic workspace. Preserve the storage account, containers, versions and the original Terraform state bindings. For Terraform, use an appropriately accessible encrypted state backend and inspect the refresh and plan first. For Bicep, use incremental mode under the sidecar resource group. Proceed only when the plan retains the data resources; confirm the new scoped grant and recheck the resulting output against `sidecarAfter`. The source and destination applications continue using their own subscriptions.

```powershell
python migrate.py restore @pilotArgs
python migrate.py cutover @pilotArgs
python migrate.py client @pilotArgs
python migrate.py rollback @pilotArgs
python migrate.py client @pilotArgs
```

Restore verifies the transferred subscription's new tenant, role assignment, original storage ID and staged digest before creating and reading the destination copy. Cutover and rollback open a fresh request to the selected workload, compare the actual tenant, principal, digest and transformed result, then commit the sample client's route in a transaction. An unsuccessful check keeps the previous route. Production DNS, ingress, larger datasets, change capture and non-storage dependencies need their own cutover plans. Have the subscription owner review data retention, bills and sidecar retirement after the live pilot.

## Local proof

Run `terraform test` under `terraform/`. Run `python tests/bicep_sites.py` with Bicep CLI on PATH or `BICEP_CLI` set. Both formats exercise workload and sidecar profiles.

The workload drill needs Python 3, Docker and the test dependencies in [tests/requirements.txt](tests/requirements.txt). Run `python tests/local_drill.py`. It runs the real HTTP workload twice, validates signed access tokens against two isolated issuer keys and enforces per-object roles in a test gateway. Three authenticated Azurite accounts hold the actual bytes. The drill changes the staging account's tenant and permissions, rejects cross-tenant reads and a conflicting destination, proves source and destination receipts, and preserves the current route on failed rollback. Azure management, Graph, managed identity issuance and the directory transfer are simulated locally. Real App Service deployment, Entra policy and group membership, Azure RBAC propagation, subscription eligibility, transfer and diagnostic ingestion require the two tenants.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.41 | $12.41 | $148.92 |
| Including example usage | $0.42 | $12.67 | $152.02 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
