# Azure Tags Governance

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #224 — Azure Policy to auto-inherit Resource Group tags onto child resources.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_policy_definition` | Tag inheritance modify policy |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform diagnostics

The tag policy assignment has no resource-scoped log category in the Azure Monitor index. The existing optional workspace and identity are available for integration. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## AVM compatibility

**Bicep.** This subscription deployment authors a standalone policy definition for inherited tags. The published policy assignment modules deploy a different resource, and ALZ definition patterns target management groups.

**Terraform.** The starter defines subscription policy artifacts without assigning them. The published assignment pattern requires a policy definition ID and creates a new assignment. The ALZ pattern creates its custom policy artifacts at management-group scope.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
