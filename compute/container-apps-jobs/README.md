# Pattern #102 — Azure Container Apps Jobs

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Scheduled and event-driven Container App Jobs pattern for batch processing, data pipelines,
and queue-driven workloads. Deploys a Container Apps Environment backed by Log Analytics,
a Storage Account with blob container and queue, a cron-scheduled job, and a KEDA
Azure Queue-triggered event-driven job. Both jobs use SystemAssigned managed identities
with Storage Blob Data Contributor RBAC on the storage account.

## Source

<https://learn.microsoft.com/en-us/azure/container-apps/jobs>

## Category

Compute

## Implementation Status

| Layer     | Terraform (`terraform/main.tf`) | Bicep (`bicep/main.bicep`) |
|-----------|:---------------------:|:--------------------------:|
| IaC       | ✅                    | ✅                         |
| README    | ✅                    | ✅                         |
| ARCHITECTURE | ✅                 | ✅                         |

## Architecture Overview

A Container Apps Environment provides the managed runtime. The scheduled job fires on
a cron expression (default: every 6 hours). The event-driven job scales from zero using
KEDA's `azure-queue` scaler — a message on the Storage Queue triggers execution up to
`eventJobMaxExecutions` concurrent instances. Both jobs pull their container image from
a configurable registry and write results to a Blob container. Managed identities remove
the need for stored credentials for blob access.

## Deployed Resources

| Resource Type | Name Pattern | Purpose |
|---|---|---|
| Log Analytics Workspace | `log-<base>` | Job and environment logs |
| Storage Account | `st<project><env><suffix>` | Blob output + trigger queue |
| Blob Container | `job-output` | Job result storage |
| Storage Queue | `job-queue` | KEDA event trigger source |
| Container Apps Environment | `cae-<base>` | Managed job runtime |
| Container App Job (scheduled) | `job-scheduled-<base>` | Cron-driven batch job |
| Container App Job (event) | `job-event-<base>` | Queue-driven event job |
| Role Assignment ×2 | guid-based | Storage Blob Data Contributor |

## Prerequisites

- Azure subscription with `Microsoft.App` and `Microsoft.Storage` providers registered
- Azure CLI ≥ 2.53 or Bicep CLI ≥ 0.22
- Resource group created before deployment
- Container image accessible from the Container Apps Environment

## Usage

```bash
az deployment group create \
  --resource-group rg-<project>-<env> \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp environment=dev resourceSuffix=001 \
               owner=team@example.com costCenter=CC-123
```

## Customization

| Parameter | Default | Notes |
|---|---|---|
| `jobImage` | `mcr.microsoft.com/azure-cli:latest` | Replace with your workload image |
| `cronExpression` | `0 */6 * * *` | Standard cron syntax |
| `eventJobMaxExecutions` | `10` | Cap concurrent queue-driven executions |
| `jobCpu` / `jobMemory` | `1` / `2Gi` | Size to workload requirements |
| `jobTimeoutSeconds` | `1800` | Increase for long-running batch jobs |

## Operational Considerations

- Job execution logs stream to Log Analytics; query via `ContainerAppConsoleLogs_CL`.
- Failed executions are retried up to `jobRetryLimit` times before marking as failed.
- Monitor queue depth to right-size `eventJobMaxExecutions`.
- Rotate storage account keys or switch to managed-identity queue auth for production.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.03 | $168.41 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Container Apps Jobs are billed per vCPU-second and memory GiB-second of execution time.
- Idle environments with no running replicas incur only the environment base fee.
- Storage account costs are minimal for queue and blob; review if job output volume is large.

## Security Considerations

- Both jobs use SystemAssigned managed identities; no credentials stored in environment vars.
- Storage account enforces HTTPS-only and TLS 1.2 minimum.
- Public blob access is disabled; all access is via RBAC.
- The KEDA queue scaler uses a connection string secret — migrate to workload identity for hardened environments.

## Known Gaps

- No VNet integration; jobs run on the public Container Apps Environment data plane.
- KEDA queue scaler uses a connection string; workload-identity-based auth is not yet configured.
- No dead-letter queue handling for failed event job messages.

## Next Steps

- Integrate with a private VNet using `infrastructureSubnetId` on the environment.
- Replace the KEDA connection string with Azure Workload Identity federation.
- Add a dead-letter queue and alerting for failed job executions.
- Parameterise registry credentials for private container registries.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-app-managedenvironment 0.2.1](https://registry.terraform.io/modules/Azure/avm-res-app-managedenvironment/azurerm/0.2.1). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/container-apps-jobs/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/app/job 0.7.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/app/job/0.7.2/avm/res/app/job).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Check the parent storage account ARM ID for each container and queue in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
