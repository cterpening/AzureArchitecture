# Microsoft Fabric analytics and federated data access

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The [Fabric Warehouse scenario](warehouse/) stages a sales CSV in ADLS, loads it through the workspace identity, and reconciles product dimensions and order-line facts with independent source controls.

The [regional warehouse recovery scenario](regional-recovery/) captures deployed SQL definitions and warehouse data in a second region. Its drill stops the primary, restores the approved watermark and measures elapsed time through the first verified report.

The [enterprise BI scenario](enterprise-bi/) adds a Direct Lake semantic model and a Power BI report over those warehouse tables. Its DAX checks reconcile category totals and verify the sales lines visible to each reporting role.

The [SQL-first warehouse medallion scenario](warehouse-medallion/) captures raw deliveries, validates source revisions and publishes carrier performance. Its development and production checks gate releases on schema compatibility and independent control totals.

**Category** `data`. **Local status** Terraform, Bicep and the Fabric REST client have offline test coverage. The starter supports a producer-owned ADLS Gen2 data product read through a consuming domain’s Fabric lakehouse. The producer controls the data, network exceptions and Azure roles. The consuming domain controls the workspace, connection, shortcut and downstream readers. [Microsoft’s federated access architecture](https://learn.microsoft.com/en-us/azure/architecture/guide/fabric/fabric-secure-federated-access) · [Topology and ownership](ARCHITECTURE.md)

| Setting | Terraform | Bicep |
| --- | --- | --- |
| Original resources | Resource group, ADLS companion with `raw` and `curated` filesystems, user-assigned identity with companion storage access, optional Log Analytics and storage diagnostics. | Existing group, ADLS companion account, Key Vault, user-assigned identity and Log Analytics. |
| Fabric capacity | Reuse an existing F capacity by default. Set `fabric_capacity` (name, SKU, administrator UPN) to create a paid capacity. | Creates F2 by default. Supply a real `fabricAdminEmail` or set `deployFabricCapacity=false` to reuse a paid F capacity. |
| Governed product | `federated_product` in the [Terraform example](terraform/terraform.tfvars.example) | `federatedProduct` in the [Bicep example](bicep/federated-example.bicepparam) |
| With the product enabled | Both formats add a separate firewall-restricted account, its private `published` container, the approved workspace resource-instance rule, one publisher subnet rule and three scoped Azure RBAC grants. | The product's read/write/delete logs go to Log Analytics. Terraform can omit monitoring with `enable_monitoring=false`. |

Choose **one** infrastructure entry point for each deployment. The original companion account serves different clients and keeps its own network configuration. Upload data approved for sharing to the separately provisioned product account. [Terraform resources](terraform/federated-product.tf) · [Bicep entry](bicep/main.bicep) · [Bicep product module](bicep/federated-product.bicep)

## Prepare the participating teams

1. In the same Microsoft Entra tenant, select a consumer domain workspace assigned to a **purchased Fabric F capacity**. Create its Fabric-managed workspace identity and grant that identity Contributor in its own workspace as required by trusted workspace access. Record the workspace GUID and the identity’s **service principal object ID**. The separate user-assigned identity produced by the Azure baseline is for companion infrastructure. Create a lakehouse in the consumer workspace and record its item GUID. If you need a new capacity, deploy the baseline first, assign a workspace to it in Fabric, create the identity and return to deploy the product. [Trusted workspace prerequisites](https://learn.microsoft.com/en-us/fabric/security/security-trusted-workspace-access) · [Fabric workspace identity](https://learn.microsoft.com/en-us/fabric/security/workspace-identity)
2. The producer selects a unique storage account name, a security group for the publishing engineers and their existing subnet. Enable the appropriate `Microsoft.Storage` service endpoint on the publisher subnet or use `Microsoft.Storage.Global` for supported cross-region access. Give the Azure deployer rights to create the resources and role assignments and join the subnet to the storage network rule. Record the product owner, approved consumer workspace, data classification and support contact in your access agreement. [Storage network security](https://learn.microsoft.com/en-us/azure/storage/common/storage-network-security)
3. Grant consumers only the lakehouse/item and OneLake permissions required to read the published shortcut. Keep production administration, engineering and consumption groups separate. Workspace members with write roles have broad data access. Select a dedicated consumption workspace if analysts need workspace-wide Viewer access. Domain assignment organizes ownership. Authorization depends on workspace and item grants, source identity and downstream access. [OneLake shortcut security](https://learn.microsoft.com/en-us/fabric/onelake/onelake-shortcut-security) · [Workspace roles](https://learn.microsoft.com/en-us/fabric/fundamentals/roles-workspaces)

## Preview and deploy the Azure resources

Use lower-case alphanumeric project and suffix values. Replace every example GUID, subnet and storage name. Select the correct tenant and subscription. The examples below assume PowerShell 7 started in this folder. With Terraform, copy the editable sample outside source control and keep the same state and variable file for subsequent changes.

```powershell
terraform -chdir=terraform init
terraform -chdir=terraform plan -var-file=<your-product.tfvars> -out=product.tfplan
terraform -chdir=terraform apply product.tfplan
terraform -chdir=terraform output -json shortcut_contract | Set-Content -Encoding utf8 contract.json
```

For Bicep, copy the sample beside the template, edit it, and target a dedicated resource group. Bicep's default capacity name now uses lowercase letters and digits, as required by the capacity API. If an earlier customized deployment created a capacity, set `capacityNameOverride` to its actual name before previewing to avoid provisioning another. Existing workspaces must be assigned to the intended capacity in Fabric. [ARM capacity naming and SKUs](https://learn.microsoft.com/en-us/rest/api/microsoftfabric/fabric-capacities/create-or-update?view=rest-microsoftfabric-2023-11-01)

```powershell
az deployment group what-if --resource-group <resource-group> --parameters bicep/product.local.bicepparam
az deployment group create --name fabric-product --resource-group <resource-group> --parameters bicep/product.local.bicepparam
az deployment group show --name fabric-product --resource-group <resource-group> --query properties.outputs.shortcutContract.value -o json | Set-Content -Encoding utf8 contract.json
```

The same publisher accepts the NetApp starter’s S3-compatible bucket contract for an existing standard-mode Fabric gateway. [NetApp-to-Fabric integration](../../storage/azure-netapp-files/OBJECT_ACCESS.md)

## Publish and verify the shortcut

From the authorized publisher subnet, upload a non-sensitive fixture as a member of the producer group. Use Microsoft Entra authentication (`az storage blob upload --auth-mode login --account-name <product-account> --container-name published --name access-check.txt --file <fixture>`). Allow time for new network rules and RBAC to propagate.

In Fabric, configure an ADLS Gen2 connection for the account root `https://<product-account>.dfs.core.windows.net` with **Workspace identity** authentication for the approved workspace. When prompted to test a specific path, use `published`. Record the connection GUID and give the shortcut operator permission to use that connection. The operator also needs workspace read, item read/write and API consent for the relevant workspace, item, connection and OneLake operations. Use an Azure CLI login for the same tenant with the required Fabric permissions. [ADLS connection setup](https://learn.microsoft.com/en-us/fabric/data-factory/connector-azure-data-lake-storage-gen2) · [Fabric connection API](https://learn.microsoft.com/en-us/rest/api/fabric/core/connections/get-connection) · [Create shortcut API](https://learn.microsoft.com/en-us/rest/api/fabric/core/onelake-shortcuts/create-shortcut)

```powershell
python examples/publish_shortcut.py contract.json --lakehouse-id <lakehouse-guid> --connection-id <connection-guid>
python examples/publish_shortcut.py contract.json --lakehouse-id <lakehouse-guid> --connection-id <connection-guid> --apply
```

The default command reads the workspace, lakehouse, connection and existing shortcut. It checks the actual workspace principal against the Azure contract and requires a connection reporting the expected account root and credential type. The apply command creates `Files/published_product` with conflict policy `Abort`. Repeated calls accept an identical target and refuse a differing connection, transform or source. Rerun preview after a timeout, permission change or HTTP 429. This example uses the public Azure Fabric API and DFS hostnames. [Client source](examples/publish_shortcut.py)

Use an approved consumer identity to open the fixture through `Files/published_product/access-check.txt` in the destination lakehouse. In a dedicated trial, check that a write through that shortcut is denied and a user without the destination item/data permissions cannot read it. With a separately approved control container and fixture, check that the workspace identity cannot read the control data. Record the engine, effective identity, grants and results. This example exposes files. SQL, semantic-model and other consumption paths need separate permission tests. [Architecture and live validation](ARCHITECTURE.md)

## Local checks

Run these from this folder, using Terraform 1.13.5, Bicep CLI 0.49.2 and Python 3.10 or later. The client and its loopback tests use the Python standard library. The tests run without Fabric credentials.

```powershell
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
python -m unittest discover -s tests -p test_shortcut.py -v
```

Four Terraform mock plans cover the baseline, governed product, existing/new capacity, diagnostics and invalid capacity names. Two Bicep parameter builds and snapshots cover the baseline and the governed product. A negative control detects a widened storage firewall exception. Six HTTP client tests cover preview, publish/replay, concurrent creation, target drift, permission denial and identity/connection checks. Actual Azure RBAC, endpoint propagation, paid capacity and Fabric authorization require a tenant. [Terraform tests](terraform/tests/federated.tftest.hcl) · [Bicep tests](bicep/tests/validate.py) · [HTTP tests](tests/test_shortcut.py)

## Cost, adoption and cleanup

Budget for provisioned F capacity, storage, transactions, network access and log ingestion and retention. The optional product adds one LRS storage account. Reusing a paid capacity avoids provisioning a second capacity and still consumes capacity units. Capacity and LRS placement are availability and residency decisions for each environment. [Capacity planning](https://learn.microsoft.com/en-us/fabric/admin/capacity-planning)

Terraform's existing resources keep their addresses. Check the plan for resource-name collisions and existing RBAC assignments before adoption. Import pre-existing resources you intend to manage. For removal, notify consumers, remove the shortcut from the lakehouse, remove unused connections and product grants, and verify that access is revoked. Preserve required source data and logs before approving a Terraform destroy plan or deleting a dedicated Azure group. In incremental Bicep deployments, omitting the product or setting `deployFabricCapacity=false` retains existing Azure resources and grants. Remove those individually after reviewing their exact IDs. Azure and Fabric have separate lifecycles. Reassign any dependent Fabric workspaces before retiring capacity.

The original Terraform diagnostic settings still project account metrics and blob logs to Log Analytics. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-fabric-capacity 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-fabric-capacity/azure/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/microsoft-fabric-analytics/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/fabric/capacity 0.1.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/fabric/capacity/0.1.2/avm/res/fabric/capacity).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `Transaction` through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Greenfield batch lakehouse

Build and import a versioned PySpark notebook into a Fabric lakehouse on the starter’s capacity. It retains raw order revisions and their source batch, deduplicates corrected orders and publishes regional totals. [Lakehouse items, fixture and reproducible Spark test](greenfield/README.md)

## End-to-end Fabric reporting

Trace a source order through the notebook to a paginated Power BI report. Regional totals are checked against silver records and their latest bronze revisions. [Report, dataset and acceptance checks](reporting/README.md)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $13.98 | $167.81 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
