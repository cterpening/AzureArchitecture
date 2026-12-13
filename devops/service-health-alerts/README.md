# Azure Service Health + Alerts

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

The native Terraform starter sends incidents, planned maintenance and advisories for selected Azure services and regions to one email action group. It deploys three subscription-scoped Activity Log alert rules.

## Source

[Azure Service Health overview](https://learn.microsoft.com/en-us/azure/service-health/overview)

## Category

`devops`

## Status

`implemented`

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────────────┐
│  Azure Subscription (scope for all alerts)                            │
│                                                                       │
│  Resource Group: rg-svchealth-dev                                     │
│                                                                       │
│  Action Group: ag-svchealth-dev                                       │
│   └─ Email: ops-team@example.com                                     │
│                                                                       │
│  Activity Log Alerts (subscription-scoped):                           │
│   ├─ alert-svchealth-issue-dev     (ServiceHealth / Incident)         │
│   ├─ alert-svchealth-maintenance-dev (ServiceHealth / Maintenance)   │
│   └─ alert-svchealth-advisory-dev  (Informational or ActionRequired) │
│                                                                       │
│  Monitored Regions: eastus2, westus2, Global                         │
└──────────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | Resources container |
| Action Group | `ag-svchealth-{env}` | Email notification |
| Service Issue Alert | `alert-svchealth-issue-{env}` | Outages / Incidents |
| Maintenance Alert | `alert-svchealth-maintenance-{env}` | Planned maintenance |
| Advisory Alert | `alert-svchealth-advisory-{env}` | Health advisories |

## Service Health Event Types

| Event Type | Terraform Value | Description |
|---|---|---|
| Incident | `Incident` | Active service outage |
| Maintenance | `Maintenance` | Upcoming planned maintenance |
| Informational | `Informational` | Health advisories, deprecations |
| ActionRequired | `ActionRequired` | Customer action needed |

## Prerequisites

- Terraform 1.11.0 or later for native Terraform, or Azure CLI with Bicep
- Subscription-level permissions (`Monitoring Contributor`)
- Valid email address for notifications

## Usage

### Terraform

Native Terraform pins AzureRM 5.16.0. Set `ARM_SUBSCRIPTION_ID` to the monitored subscription. Each alert rule is located in `global`. Use `monitored_regions` to choose which service events trigger notifications. For an existing deployment, back up state, run `terraform init -upgrade`, and inspect a saved plan to confirm all three rules retain their locations, subscription scope, filters and action group. A change to the rule location forces replacement. [Provider upgrade guidance](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

```bash
cd devops/service-health-alerts/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README. The native Bicep template deploys the incident and maintenance rules across the subscription. The advisory rule and the filters for affected regions and services are available in native Terraform.

```bash
az deployment group create \
  --resource-group rg-svchealth-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=svchealth alertEmailAddress=ops@example.com
```

## Customization

- Add specific services to `monitored_services` (e.g., `["Azure Kubernetes Service", "Azure OpenAI"]`)
- Add additional regions to `monitored_regions` as workloads expand
- Add webhook/Logic App receiver to Action Group for automated ITSM ticket creation

## Operational Considerations

- Service Health alerts fire based on Azure's internal health events, not resource metrics
- Always use `Global` in `monitored_regions` to catch global service events
- Activity Log Alerts are subscription-scoped — one set covers all resources
- Check Azure Service Health dashboard for current and historical incidents

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Activity Log Alerts: **free** (no charge per alert rule)
- Action Group email notifications: free
- Service Health events do not consume Log Analytics credits

## Security Considerations

- Alerts expose environment information via email — use distribution lists
- Restrict Action Group write access to `Monitoring Contributor` role
- Service Health data is read-only — no write operations to Azure resources

## Known Gaps / Post-Deploy Steps

- For resource-group-specific routing, process the subscription alert downstream.
- Webhook integration for ITSM (ServiceNow, PagerDuty) not included
- Historical incident reporting not included — use Azure Status History in portal

## Next Steps

- Add Logic App webhook for automated PagerDuty/ServiceNow incident creation
- Add additional services to `monitored_services` for fine-grained filtering
- Integrate with Azure Monitor Workbooks for health dashboard visualization

Terraform keeps the Log Analytics workspace in both monitoring-flag configurations. The primary resource type has no Azure Monitor resource-log or metric categories for a diagnostic setting. Review any proposed removal of the old diagnostic setting when upgrading existing state. [Azure Monitor supported resources](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/service-health-alerts/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/insights/activity-log-alert 0.4.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/insights/activity-log-alert/0.4.2/avm/res/insights/activity-log-alert).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-insights-actiongroup 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-insights-actiongroup/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
