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

## Collect performance counters from an Arc-enabled server

All four Terraform and Bicep entry points can collect guest CPU and available memory from one existing Windows or Linux Azure Arc server. Supply its name and resource group in the deployment subscription to opt in. The templates look up the host’s operating system, install Azure Monitor Agent in the host’s region, and associate a data collection rule with that machine. The rule sends one-minute samples to the starter’s Log Analytics workspace. This covers guest performance collection from Microsoft’s hybrid monitoring architecture. Fleet onboarding, a private ingestion endpoint, dependency mapping and SIEM forwarding require separate configuration. [Hybrid monitoring architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/hybrid-perf-monitoring) · [Performance counter collection](https://learn.microsoft.com/en-us/azure/azure-monitor/vm/data-collection-performance)

The host needs an online Connected Machine agent with a system-assigned identity, extension installation enabled and outbound access to the public Azure Monitor endpoints. The deployment identity needs to read the host and manage its extension, the rule and its association in the host resource group. Use a supported workspace region. Check for an existing agent or collection rule on the host first. If another deployment owns the agent, coordinate ownership before adopting it. Overlapping rules can ingest the same counter twice. [Azure Monitor Agent requirements](https://learn.microsoft.com/en-us/azure/azure-monitor/agents/azure-monitor-agent-requirements)

Add this object to the variable file for either Terraform implementation and keep `enable_monitoring = true`.

```hcl
arc_host = {
  name                = "branch-01"
  resource_group_name = "rg-machines"
}
```

For Bicep, add the following to your existing parameter file.

```bicep
param arcHost = {
  name: 'branch-01'
  resourceGroupName: 'rg-machines'
}
```

After deployment, open **Logs** in the destination workspace and substitute the server’s full Arc resource ID below. Confirm that the result includes recent CPU and memory samples for that host. Windows reports `Available MBytes` and Linux reports `Available MBytes Memory`. A heartbeat by itself does not confirm that either counter arrived.

```kusto
let hostId = "/subscriptions/<subscription>/resourceGroups/<group>/providers/Microsoft.HybridCompute/machines/<host>";
Perf
| where TimeGenerated > ago(30m) and _ResourceId =~ hostId
| where CounterName in ("% Processor Time", "Available MBytes", "Available MBytes Memory")
| summarize Samples=count(), Latest=max(TimeGenerated) by Computer, ObjectName, CounterName
```

Ingestion and retention incur workspace charges. Removing `arc_host` from Terraform plans removal of this configuration’s agent, rule and association. Omitting `arcHost` from an incremental Bicep deployment leaves previously created resources in place. To stop collection, remove this rule’s association on the host, then remove the rule if unused. Keep a shared agent while other collection rules need it.

From the starter directory, run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate`, `terraform -chdir=terraform test` and `python bicep/tests/validate.py` with Terraform 1.17.3 and Bicep CLI 0.49.2. The tests check both operating systems, resource scope, workspace routing and default behavior. Live extension health and receipt of samples require a connected host.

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

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.05 | $1.50 | $18.00 |
| Including example usage | $0.50 | $15.30 | $183.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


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

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The mock plans run locally and exercise the default action group, the monitoring toggle, and optional Linux and Windows Arc collection. The workload uses [avm-res-insights-actiongroup 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-insights-actiongroup/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
