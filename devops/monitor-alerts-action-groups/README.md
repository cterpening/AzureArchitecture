# Azure Monitor Alerts + Action Groups

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Azure Monitor alerting infrastructure with Log Analytics workspace, Action Group (email notifications), metric alert for CPU > 85%, activity log alert for resource deletion, and a log query alert for error-level diagnostics. Provides a reusable foundation for observability and incident response.

## Source

[Azure Monitor overview](https://learn.microsoft.com/en-us/azure/azure-monitor/overview)

## Category

`devops`

## Status

`implemented`

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-monitor-dev                                       │
│                                                                       │
│  Log Analytics Workspace: log-monitor-dev (PerGB2018, 30d retention)  │
│                                                                       │
│  Action Group: ag-monitor-dev                                         │
│   └─ Email: ops-team@example.com (common alert schema)               │
│                                                                       │
│  Alerts:                                                              │
│   ├─ Metric Alert: CPU > 85% (5-min window, severity 2)              │
│   ├─ Activity Log Alert: Resource group delete operations            │
│   └─ Log Query Alert: > 10 AzureDiagnostics errors in 5 min         │
└──────────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| Log Analytics Workspace | `log-{workload}-{env}` | PerGB2018, 30d retention |
| Action Group | `ag-{workload}-{env}` | Email notification |
| Metric Alert | `alert-cpu-high-{env}` | VM CPU > 85% |
| Activity Log Alert | `alert-resource-delete-{env}` | Delete operations |
| Log Query Alert | `alert-error-logs-{env}` | Error count > 10 |

## Prerequisites

- Terraform 1.11.0 or later for native Terraform, or Azure CLI with Bicep
- Valid email address for alert notifications
- `Microsoft.Insights` resource provider registered

## Usage

### Terraform

Native Terraform pins AzureRM 5.16.0 and requires `ARM_SUBSCRIPTION_ID`. The resource deletion alert uses the `global` location that AzureRM 3.117.1 selected by default. For an existing deployment, review a state-backed plan against the current alert location, resource group scope, deletion operation and action group. Changing the alert location causes replacement. [Provider upgrade steps](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation) · [Activity log alert schema](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/r/monitor_activity_log_alert.html.markdown)

For an offline check, run `terraform init -backend=false`, `terraform validate` and `terraform test` in the native Terraform folder with Terraform 1.13.5. The mock plans exercise both the default inputs and a different region, email receiver and retention period.

```bash
cd devops/monitor-alerts-action-groups/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README. The Bicep template deploys the workspace, action group, CPU alert and log-query alert. Use native Terraform for the additional resource deletion alert.

```bash
az deployment group create \
  --resource-group rg-monitor-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=monitor alertEmailAddress=ops@example.com
```

## Customization

- Add webhook/Logic App/ITSM receivers to the Action Group for PagerDuty, ServiceNow integration
- Add more metric alerts for memory, disk, latency, 5xx error rate, etc.
- Change `alert_email_address` to a distribution list for team-wide notifications
- Adjust thresholds and window sizes to match your SLO/SLI targets

## Operational Considerations

- Common alert schema standardizes the JSON payload across all alert types
- Metric alerts evaluate every `frequency` period; log query alerts can be delayed by ingestion
- Action Groups support up to 10 email addresses, 10 webhooks, and integrations with ITSM tools
- Use alert suppression rules to avoid notification storms during maintenance

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.05 | $1.50 | $18.00 |
| Including example usage | $0.50 | $15.30 | $183.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Log Analytics: ~\$2.76/GB ingested (PerGB2018 pricing)
- Metric alerts: first 1,000 alerts/month free; ~\$0.10 per alert rule beyond
- Activity log alerts: free
- Log query alerts: ~\$0.10/rule/month
- Action Group notifications: email is free; SMS/voice incur additional charges

## Security Considerations

- Email notifications may expose environment details — use generic distribution list
- Restrict Action Group management to `Monitoring Contributor` role
- Log data retention: 30 days default; extend for compliance requirements
- Use RBAC to restrict workspace access (Log Analytics Reader vs Contributor)

## Known Gaps / Post-Deploy Steps

- Webhook/Logic App integrations for ITSM not included
- Diagnostic settings on specific resources not included — add per resource
- Alert processing rules (suppression during maintenance) not included

## Next Steps

- Add webhook receiver for PagerDuty/Opsgenie integration
- Configure alert processing rules for maintenance windows
- Extend log retention to 90+ days for SOC/compliance requirements

Terraform keeps the Log Analytics workspace in both monitoring-flag configurations. The primary resource type has no Azure Monitor resource-log or metric categories for a diagnostic setting. Review any proposed removal of the old diagnostic setting when upgrading existing state. [Azure Monitor supported resources](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/monitor-alerts-action-groups/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/insights/action-group 0.8.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/insights/action-group/0.8.0/avm/res/insights/action-group).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-insights-actiongroup 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-insights-actiongroup/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
