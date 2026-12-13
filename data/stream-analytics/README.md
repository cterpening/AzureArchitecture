# Azure Stream Analytics

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #189 — Real-time data stream processing with Azure Stream Analytics.

## Overview

Azure Stream Analytics is a fully managed, serverless real-time analytics service for processing IoT, event, and time-series data. This pattern deploys an ASA job with 3 streaming units.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| ASA Job | `Microsoft.StreamAnalytics/streamingjobs` | Stream processing |

Terraform enables monitoring by default. The job's diagnostic setting sends the `allLogs` category group and `AllMetrics` to Log Analytics. Setting `enable_monitoring = false` omits the diagnostic setting, workspace and monitoring identity. The Bicep template provisions the job in an existing resource group.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Before a live plan, set `ARM_SUBSCRIPTION_ID` to the target subscription and confirm that `Microsoft.StreamAnalytics` is registered. Monitoring also uses `Microsoft.Insights`, `Microsoft.OperationalInsights` and `Microsoft.ManagedIdentity`. AzureRM 5 leaves registration to the subscription by default. [Provider registration changes](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/guides/5.0-upgrade-guide#resource-provider-registration-changes)

For an existing 3.x deployment, back up the state and retain the current lock file. Review a plan with the existing configuration first. In a working copy of the updated starter, temporarily pin AzureRM to 4.58.0, run `terraform -chdir=terraform init -upgrade` and review the plan against the same backend, workspace and inputs. Repeat with the shipped 5.16.0 pin. Check the job for replacement and confirm that the diagnostic setting keeps its workspace, logs and metrics before applying. [AzureRM 4 upgrade guide](https://registry.terraform.io/providers/hashicorp/azurerm/4.58.0/docs/guides/4.0-upgrade-guide) · [AzureRM 5 upgrade guide](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/guides/5.0-upgrade-guide)

## References

- [Azure Stream Analytics overview](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-introduction)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.StreamAnalytics/streamingjobs.

**Terraform.** The original deploys Microsoft.StreamAnalytics/streamingjobs. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload. The streaming job is the focal resource. No Event Hubs namespace is declared in this root to support a partial variant.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $7.92 | $240.90 | $2,890.80 |
| Including example usage | $8.37 | $254.70 | $3,056.40 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
