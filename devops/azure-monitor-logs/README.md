# Azure Monitor Logs

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #220 — Centralized Log Analytics Workspace with Container Insights and VM Insights solutions.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_log_analytics_workspace` | 90-day PerGB2018 workspace |
| `azurerm_log_analytics_solution` (ContainerInsights) | AKS monitoring |
| `azurerm_log_analytics_solution` (VMInsights) | VM performance maps |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-operationalinsights-workspace 0.7.0](https://registry.terraform.io/modules/Azure/avm-res-operationalinsights-workspace/azurerm/0.7.0). Preserves the original workspace customer ID output and optional workspace creation. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/azure-monitor-logs/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/operational-insights/workspace 0.16.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/operational-insights/workspace/0.16.2/avm/res/operational-insights/workspace). The workspace preserves resource-context access, local authentication, and uncapped ingestion when the original template leaves these settings unspecified.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
