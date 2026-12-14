# Pattern #106 — Azure Service Bus Premium (Sessions + Dead-Letter)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Deploys an **Azure Service Bus Premium** namespace with session-enabled queues, dead-letter configuration, a pub/sub topic with subscription, and full diagnostic logging. Premium SKU provides dedicated capacity, network isolation readiness, and large message support.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Container for all resources |
| Log Analytics Workspace | `law-<project>-<suffix>` | Operational log sink |
| Service Bus Namespace | `sb-<project>-<suffix>` | Premium messaging broker |
| Queue: orders | `orders` | Session-enabled order processing |
| Queue: notifications | `notifications` | Fire-and-forget notifications |
| Topic: events | `events` | Pub/sub event distribution |
| Subscription | `analytics-sub` | Analytics consumer on events topic |
| Diagnostic Setting | `diag-sb-<suffix>` | Logs + metrics to Log Analytics |

## Prerequisites

- Azure subscription with `Microsoft.ServiceBus` provider registered
- Premium SKU is billed per messaging unit (capacity=1 minimum)
- Local auth is disabled — use managed identity or connection strings from Key Vault

## Usage

### Terraform

```hcl
module "service_bus" {
  source       = "./integration/service-bus-premium/terraform"
  project_name = "myproject"
  environment  = "prod"
  location     = "eastus"
  owner        = "integration-team"
  cost_center  = "CC-3001"
}
```

### Bicep

```bash
az deployment group create \
  --resource-group rg-myproject \
  --template-file bicep/main.bicep \
  --parameters projectName=myproject environment=prod location=eastus \
               owner=integration-team costCenter=CC-3001
```

## Inputs

| Variable | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name, max 14 chars |
| `environment` | string | — | Environment label |
| `location` | string | — | Azure region |
| `log_retention_days` | number | `30` | Log retention in days |

## Outputs

| Output | Description |
|---|---|
| `servicebus_namespace_name` | Namespace name |
| `servicebus_namespace_endpoint` | AMQP endpoint URL |
| `orders_queue_name` | Orders queue name |
| `events_topic_name` | Events topic name |
| `log_analytics_workspace_id` | Workspace resource ID |

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-servicebus-namespace 0.5.0](https://registry.terraform.io/modules/Azure/avm-res-servicebus-namespace/azurerm/0.5.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/service-bus-premium/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/service-bus/namespace 0.17.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/service-bus/namespace/0.17.2/avm/res/service-bus/namespace). The namespace module selects TLS 1.2 and requests zone redundancy in supported regions. An explicit access or zone setting in the starter takes precedence.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $22.26 | $677.08 | $8,124.90 |
| Including example usage | $22.71 | $690.88 | $8,290.50 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
