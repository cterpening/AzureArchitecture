# Azure Advisor + Recommendations

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #169 — Proactive governance using Azure Advisor recommendation alerts.

## Overview

Azure Advisor analyzes your configurations and usage telemetry to offer personalized, actionable recommendations. This pattern wires up Monitor Action Groups and Activity Log Alerts so Advisor recommendations trigger email notifications.

## Architecture

- **Log Analytics Workspace** — Centralized log store
- **Action Group** — Email notification target
- **Activity Log Alert** — Fires on Advisor recommendation events

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |
| Log Analytics | `Microsoft.OperationalInsights/workspaces` | Log store |
| Action Group | `Microsoft.Insights/actionGroups` | Alert routing |
| Activity Log Alert | `Microsoft.Insights/activityLogAlerts` | Advisor trigger |

## Usage

### Terraform

The native starter requires Terraform 1.11.0 or later and uses AzureRM 5.16.0. The alert stays in `global`, the location used by AzureRM 3.117.1, even when the resource group is in another region. Its existing description mentions high severity. The rule itself matches every `Recommendation` event in its resource group and emails the address supplied in `alert_email` for all severities.

For an existing installation, save the state and dependency lock file, set `ARM_SUBSCRIPTION_ID` and run `terraform -chdir=terraform init -upgrade`. Review a refreshed plan for the current alert location, scope, category and action-group ID. Changing the location replaces the alert. If the deployed rule uses a different location, match that location in the configuration before applying. [AzureRM alert location](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/resources/monitor_activity_log_alert#location) · [Provider upgrade checks](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=terraform init
terraform -chdir=terraform plan
terraform -chdir=terraform apply
```

### Bicep
```bash
az deployment group create \
  --resource-group rg-advisor-dev \
  --template-file bicep/main.bicep
```

## References

- [Azure Advisor overview](https://learn.microsoft.com/en-us/azure/advisor/advisor-overview)
- [Advisor alerts](https://learn.microsoft.com/en-us/azure/advisor/advisor-alerts-portal)

## Terraform diagnostics

Advisor recommendations are surfaced through the existing Activity Log alert and action group. The root always creates its Log Analytics workspace. The monitoring switch controls its optional user-assigned identity. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py governance/azure-advisor/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/insights/activity-log-alert 0.4.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/insights/activity-log-alert/0.4.2/avm/res/insights/activity-log-alert).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-insights-activitylogalert 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-insights-activitylogalert/azurerm/0.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
