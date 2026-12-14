# Azure Monitor Workbooks

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Summary
Azure Monitor Workbooks provide rich, interactive dashboards combining Log Analytics KQL queries, metrics, parameters, and markdown into a single pane. This pattern provisions a Log Analytics workspace and a shared workbook template.

## Source
[Azure Monitor Workbooks overview](https://learn.microsoft.com/en-us/azure/azure-monitor/visualize/workbooks-overview)

## Category
devops

## Status
✅ implemented

## Architecture Overview
A Log Analytics workspace is provisioned as the data source. An Application Insights Workbook resource is created with a starter template including a time range parameter and a health overview text section. Teams extend the template with their KQL queries.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_log_analytics_workspace` | Primary data source for KQL queries |
| `azurerm_application_insights_workbook` | Shared workbook template |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd devops/monitor-workbooks/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Edit `data_json` to add KQL query tiles, metric charts, and grid visualisations
- Set `source_id` to an Application Insights resource to link AI telemetry
- Share the workbook with specific resource groups using RBAC `Monitoring Reader` role

Terraform keeps the Log Analytics workspace in both monitoring-flag configurations. The primary resource type has no Azure Monitor resource-log or metric categories for a diagnostic setting. Review any proposed removal of the old diagnostic setting when upgrading existing state. [Azure Monitor supported resources](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.Insights/workbooks.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Insights/workbooks.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
