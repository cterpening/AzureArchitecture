# Real-time Analytics with Microsoft Fabric

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

**Pattern #261** | Category: `data` | CAF-compliant

## Overview

Real-time analytics pipeline using Microsoft Fabric, Azure Event Hubs for streaming ingestion, and a separate ADLS Gen2 landing account. Microsoft Fabric unifies analytics workloads — Real-Time Intelligence, Data Engineering, and Data Science — under a single SaaS platform backed by OneLake.

For playback instrumentation, Eventstream routing, Eventhouse KQL, dashboard tiles and alerting, see the [media observability guide](MEDIA_OBSERVABILITY.md).

For a Service Bus topic routed through Fabric Eventstream to replay-safe inventory queries, see the [retail inventory deployment and drill](retail/README.md).

## Architecture

```
Event Producers → Event Hubs (Standard, 4 partitions)
                       ↓
              Fabric Eventstream
                       ↓
              Eventhouse KQL database
                       ↓
          Real-Time Dashboard and Activator
```

## Source

[Real-time analytics with Microsoft Fabric](https://learn.microsoft.com/en-us/azure/architecture/data-guide/fabric/fabric-where-to-start)

## Resources Deployed

| Resource | Name Pattern | Notes |
|----------|-------------|-------|
| Resource Group | `rg-fabric-real-time-analytics-dev` | |
| Event Hubs Namespace | `evhns-fabric-rta-dev` | Standard, 2 throughput units, SystemAssigned MSI |
| Event Hub | `evh-realtime` | 4 partitions, 1-day retention |
| ADLS Gen2 Storage | `stfabricdev` | HNS enabled, SystemAssigned MSI |
| Data Lake Gen2 FS | `onelake` | Terraform creates this filesystem in the Azure storage account |
| Log Analytics Workspace | `law-fabric-rta-dev` | PerGB2018, 30-day retention |
| Fabric Capacity | `fabricfabricrtadev` | F2 SKU via ARM template |

## CAF Compliance

- ✅ All 6 mandatory tags (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification=Confidential)
- ✅ Managed identity: Event Hubs Namespace (SystemAssigned), Storage Account (SystemAssigned)
- ✅ Diagnostic settings: Event Hubs Namespace → Log Analytics
- ✅ CAF naming convention: prefix-workload-environment

## Usage

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="environment=prod" -var="owner=data-team"
terraform -chdir=terraform apply
```

## Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `location` | `eastus2` | Azure region |
| `environment` | `dev` | Environment tag |
| `workload` | `fabric-rta` | Workload name |
| `owner` | `platform-team@example.com` | Owner tag |
| `cost_center` | `CC-000` | Cost center tag |

## Notes

- `Microsoft.Fabric/capacities` is not yet in the azurerm 3.x provider; deployed via `azurerm_resource_group_template_deployment` with ARM JSON
- The template uses F2. Size capacity against measured event volume, query concurrency and required licensing.
- Microsoft Fabric capacity requires a Fabric-enabled subscription

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-eventhub-namespace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventhub-namespace/azurerm/0.2.0), [avm-res-fabric-capacity 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-fabric-capacity/azure/0.3.0). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/fabric-real-time-analytics/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-hub/namespace 0.15.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-hub/namespace/0.15.3/avm/res/event-hub/namespace). For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Check each Event Hub’s namespace ARM ID, partition count, and retention in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.44 | $43.80 | $525.60 |
| Including example usage | $1.89 | $57.60 | $691.20 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
