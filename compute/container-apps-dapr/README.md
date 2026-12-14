# Azure Container Apps with Dapr — Microservices Pattern

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview
Azure Container Apps with Dapr provides a fully managed microservices platform. This pattern deploys a publisher/subscriber order processing system using Dapr's pub/sub building block with Azure Service Bus as the message broker.

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│  Container Apps Environment (cae-aca-dapr-<env>)                        │
│                                                                         │
│  ┌─────────────────────┐     Dapr pub/sub      ┌────────────────────┐  │
│  │  ca-order-publisher  │ ──────────────────▶  │  ca-order-processor│  │
│  │  Dapr app-id:        │   topic: orders       │  Dapr app-id:      │  │
│  │    order-publisher   │                       │    order-processor │  │
│  │  1–3 replicas        │                       │  1–5 replicas      │  │
│  └─────────────────────┘                        └────────────────────┘  │
│            │ Dapr sidecar                            │ Dapr sidecar     │
│            └─────────────────┬──────────────────────┘                  │
│                              │                                          │
│             Dapr Component: pubsub (Service Bus Topics)                 │
└──────────────────────────────┼──────────────────────────────────────────┘
                               │
                    Service Bus Namespace (Standard)
                    Topic: orders
                    Subscription: processor-sub
```

## Components

| Resource | Purpose |
|---|---|
| Container Apps Environment | Shared runtime for all container apps |
| Service Bus Namespace | Dapr pub/sub message broker |
| Service Bus Topic: orders | Message channel between publisher and processor |
| Dapr Component: pubsub | Binds pub/sub to Service Bus with managed identity |
| Container App: order-publisher | Publishes orders via Dapr publish API |
| Container App: order-processor | Subscribes to orders via Dapr subscribe decorator |
| Container Registry | Private image registry (no admin credentials) |
| User-Assigned Identity | ACR pull + Service Bus Data Owner RBAC |
| Log Analytics Workspace | Environment and app diagnostic logs |

## CAF Naming
- Environment: `cae-aca-dapr-<env>`
- Container Apps: `ca-order-publisher`, `ca-order-processor`
- Service Bus: `sb-aca-dapr-<env>`
- Container Registry: `acracadapr<env>`
- Identity: `id-aca-dapr-<env>-aca`

## Deployment

### Terraform
```bash
cd compute/container-apps-dapr/terraform
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep

Run this example from the starter folder containing this README.
```bash
az deployment group create \
  --resource-group rg-aca-dapr-prod \
  --template-file bicep/main.bicep \
  --parameters environment=prod
```

## Post-Deploy: Assign RBAC for Managed Identity
```bash
# AcrPull
az role assignment create \
  --role "AcrPull" \
  --assignee <identity-principal-id> \
  --scope <acr-resource-id>

# Service Bus Data Owner
az role assignment create \
  --role "Azure Service Bus Data Owner" \
  --assignee <identity-principal-id> \
  --scope <servicebus-namespace-resource-id>
```

## Tags Applied
| Tag | Value |
|---|---|
| Environment | prod |
| Workload | aca-dapr |
| ManagedBy | Terraform / Bicep |
| Owner | platform-team@example.com |
| CostCenter | CC-APP-003 |
| DataClassification | Internal |

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-app-managedenvironment 0.2.1](https://registry.terraform.io/modules/Azure/avm-res-app-managedenvironment/azurerm/0.2.1). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/container-apps-dapr/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/app/managed-environment 0.17.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/app/managed-environment/0.17.1/avm/res/app/managed-environment). The Container Apps environment module uses ME_<environment-name> for the infrastructure resource group, truncated to 63 characters, when the original lets Azure choose this name. It preserves public access, zone redundancy, and peer traffic encryption from the original configuration.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.49 | $14.88 | $178.55 |
| Including example usage | $0.94 | $28.68 | $344.15 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
