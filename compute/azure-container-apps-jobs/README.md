# Azure Container Apps Jobs

The [Raincode COBOL compiler pilot](raincode-compiler/) compares an entitled build and execution against source job outputs and return codes.

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

**Category** compute. The base starter creates a manually triggered Container Apps job. An optional scheduled job mirrors MongoDB Atlas data into Fabric. Both infrastructure paths have local tests. [Terraform](terraform/azure-container-apps-jobs.tf) · [Bicep](bicep/main.bicep) · [Architecture](ARCHITECTURE.md)

The [Atlas-to-Fabric setup and recovery guide](examples/atlas-mirror/README.md) covers identity, Key Vault, initial copy, change-stream replay, deployment previews and verification.

The [private Atlas source deployment](atlas-private-link/) provisions a dedicated Azure replica set and both sides of Azure Private Link. Its acceptance client verifies endpoint-specific DNS, TLS and authenticated reads and writes from the consuming network.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_container_app_environment` | Container Apps environment |
| `azurerm_container_app_job` | Manual-trigger batch job |
| `azurerm_log_analytics_workspace` | Log destination |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-app-managedenvironment 0.2.1](https://registry.terraform.io/modules/Azure/avm-res-app-managedenvironment/azurerm/0.2.1). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/azure-container-apps-jobs/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/app/job 0.7.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/app/job/0.7.2/avm/res/app/job).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
