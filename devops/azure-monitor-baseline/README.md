# Pattern #110 — Azure Monitor Baseline

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Azure Monitor baseline with Log Analytics workspace, Application Insights, action group,
CPU metric alert, and HTTP error log alert. Provides a ready-to-use observability
foundation for any workload: structured log ingestion, distributed tracing via App
Insights, email notification routing, and two pre-configured alert rules targeting
infrastructure CPU saturation and application HTTP 5xx error rates.

## Source

<https://learn.microsoft.com/en-us/azure/azure-monitor/overview>

## Category

DevOps / Observability

## Implementation Status

| Layer        | Terraform (`terraform/main.tf`) | Bicep (`bicep/main.bicep`) |
|--------------|:---------------------:|:--------------------------:|
| IaC          | ✅                    | ✅                         |
| README       | ✅                    | ✅                         |
| ARCHITECTURE | ✅                    | ✅                         |

## Architecture Overview

A workspace-based Application Insights instance ships telemetry into a central Log
Analytics workspace, enabling KQL queries across both. An Action Group holds one or more
email receivers and is referenced by both alert rules. The CPU metric alert fires at the
resource group scope using a multi-resource metric criterion, allowing it to cover any VM
in the group. The HTTP 5xx Scheduled Query Rule runs every 5 minutes against the Log
Analytics workspace and triggers when error count exceeds `errorThreshold`.

## Deployed Resources

| Resource Type | Name Pattern | Purpose |
|---|---|---|
| Log Analytics Workspace | `log-<base>` | Central log and metric store |
| Application Insights | `appi-<base>` | Distributed tracing and request telemetry |
| Action Group | `ag-<base>` | Email notification routing |
| Metric Alert | `alert-cpu-<base>` | CPU > 80% on VMs in resource group |
| Scheduled Query Rule | `alert-http5xx-<base>` | HTTP 5xx errors > threshold (log-based) |

## Prerequisites

- Azure subscription with `Microsoft.Insights` and `Microsoft.OperationalInsights` providers registered
- Azure CLI ≥ 2.53 or Bicep CLI ≥ 0.22
- Resource group created before deployment
- For the CPU alert to fire, VMs must exist in the same resource group

## Usage

```bash
az deployment group create \
  --resource-group rg-<project>-<env> \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp environment=prod resourceSuffix=001 \
               alertEmail=ops@example.com errorThreshold=10 \
               owner=team@example.com costCenter=CC-123
```

## Customization

| Parameter | Default | Notes |
|---|---|---|
| `alertEmail` | `ops@example.com` | Replace with team distribution list |
| `errorThreshold` | `10` | Adjust to expected baseline error rate |
| `logRetentionDays` | `90` | Increase to 180/365 for compliance |

## Operational Considerations

- CPU alert uses a 5-minute window at 1-minute evaluation frequency; tune `windowSize` for noisier workloads.
- The log alert query (`requests`) requires Application Insights data flowing to the workspace.
- Action Group `groupShortName` must be ≤ 12 characters; update if `projectName` is long.
- Multiple email receivers can be added to `emailReceivers` array without redeploying other resources.

## Cost Considerations

- Log Analytics charges per GB ingested and per GB retained beyond the free tier (first 5 GB/day free).
- Application Insights sampling reduces ingestion cost for high-throughput applications.
- Metric alerts have a small per-rule monthly cost; scheduled query rules are billed per evaluation.

## Security Considerations

- App Insights connection string is exposed as a Bicep output; store it in Key Vault for production use.
- Log Analytics workspace access defaults to resource-context mode; tighten RBAC if multi-team.
- Consider enabling Diagnostic Settings on Azure resources to route platform logs to the same workspace.

## Known Gaps

- No alert for memory pressure or disk I/O; extend `metricAlerts` array as needed.
- CPU alert targets `Microsoft.Compute/virtualMachines`; PaaS services require separate metric rules.
- No smart detection or anomaly-based alerting configured.

## Next Steps

- Add memory and disk metric alerts using the same `metricAlerts` pattern.
- Configure smart detection rules on the Application Insights instance.
- Integrate with Azure Monitor Workbooks for a unified observability dashboard.
- Add webhook or Logic App receivers to the action group for automated remediation.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/azure-monitor-baseline/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/insights/action-group 0.8.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/insights/action-group/0.8.0/avm/res/insights/action-group).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-insights-actiongroup 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-insights-actiongroup/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
