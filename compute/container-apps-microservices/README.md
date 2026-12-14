# Azure Container Apps Microservices

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

> **Source**: [Azure Architecture Center — Microservices with Azure Container Apps](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/serverless/microservices-with-container-apps)
> **Category**: Compute
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

This pattern deploys a **microservices architecture on Azure Container Apps** — a fully managed serverless container platform. Multiple independent services run in a shared Container Apps Environment with VNet injection, auto-scaling, managed identity, and optional Service Bus async messaging.

## Architecture

```
┌──────────────────────────────────────────────────────────────────────────┐
│ Resource Group: rg-<project>-<env>-<suffix>                              │
│                                                                          │
│  ┌─────────────────────────────────────────────────────────────────┐    │
│  │  VNet: 10.10.0.0/16                                             │    │
│  │  ┌──────────────────────────────────────────────────────────┐   │    │
│  │  │  snet-cae  10.10.0.0/23  (delegated to App/environments)  │   │    │
│  │  │                                                           │   │    │
│  │  │  ┌─────────────────────────────────────────────────────┐  │   │    │
│  │  │  │       Container Apps Environment (CAE)               │  │   │    │
│  │  │  │                                                      │  │   │    │
│  │  │  │  ┌──────────────────┐   ┌──────────────────────┐    │  │   │    │
│  │  │  │  │  ca-frontend-*   │   │  ca-api-*            │    │  │   │    │
│  │  │  │  │  External ingress│   │  Internal only       │    │  │   │    │
│  │  │  │  │  Scale: 1-5      │   │  Scale: 1-10         │    │  │   │    │
│  │  │  │  └──────────────────┘   └──────────────────────┘    │  │   │    │
│  │  │  │           (+ more services via container_apps map)   │  │   │    │
│  │  │  └─────────────────────────────────────────────────────┘  │   │    │
│  │  └──────────────────────────────────────────────────────────┘   │    │
│  └─────────────────────────────────────────────────────────────────┘    │
│                                                                          │
│  ┌──────────────┐  ┌───────────────┐  ┌──────────────┐  ┌───────────┐  │
│  │  Azure        │  │  Service Bus  │  │  Key Vault   │  │ App       │  │
│  │  Container    │  │  orders/      │  │  (secrets)   │  │ Insights  │  │
│  │  Registry     │  │  notifications│  │              │  │ + LA      │  │
│  └──────────────┘  └───────────────┘  └──────────────┘  └───────────┘  │
│                                                                          │
│  ┌──────────────────────────────────────────────────────────────────┐   │
│  │  User-Assigned Managed Identity — AcrPull, KV Secrets, SB roles  │   │
│  └──────────────────────────────────────────────────────────────────┘   │
└──────────────────────────────────────────────────────────────────────────┘
```

## Resources Deployed

| Resource | Type | Purpose |
|----------|------|---------|
| VNet + Subnet | `azurerm_virtual_network` | VNet injection for CAE |
| Container Apps Environment | `azurerm_container_app_environment` | Shared runtime |
| Container Apps (configurable) | `azurerm_container_app` | Microservice workloads |
| Azure Container Registry | `azurerm_container_registry` | Private image store |
| Service Bus | `azurerm_servicebus_namespace` (optional) | Async messaging |
| Key Vault | `azurerm_key_vault` | Secrets management |
| App Insights | `azurerm_application_insights` | Telemetry |
| Log Analytics | `azurerm_log_analytics_workspace` | Centralized logs |
| User Identity | `azurerm_user_assigned_identity` | Secretless auth |

## CAF Compliance

- **Naming**: `cae-`, `ca-`, `acr`, `sb-`, `kv-`, `log-`, `appi-`, `id-`
- **Tagging**: 6 mandatory tags — `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`
- **Identity**: User-assigned managed identity — AcrPull, Key Vault Secrets User, Service Bus Data Sender/Receiver
- **ACR**: Admin user disabled — pull only via managed identity
- **Key Vault**: RBAC auth + soft-delete + purge protection
- **Monitoring**: ACR and Service Bus diagnostic settings → Log Analytics

## Prerequisites

- Azure subscription with Container Apps resource provider registered
- `az provider register --namespace Microsoft.App`
- `terraform` ≥ 1.0 or `az` CLI ≥ 2.50

## Deployment — Terraform

```bash
cd compute/container-apps-microservices/terraform

cp terraform.tfvars.example terraform.tfvars
# Edit: set project_name, configure container_apps map

terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

## Deployment — Bicep

Run this example from the starter folder containing this README.

```bash
az group create --name rg-caapps-dev --location eastus

az deployment group create \
  --resource-group rg-caapps-dev \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.example.json
```

## Container Apps Configuration

The `container_apps` map controls which services are deployed. Each entry creates a Container App:

```hcl
container_apps = {
  # External service (customer-facing)
  frontend = {
    image        = "myacr.azurecr.io/frontend:v1.0"
    cpu          = 0.25
    memory       = "0.5Gi"
    min_replicas = 1
    max_replicas = 5
    env_vars     = { API_URL = "https://api.internal" }
  }
  # Internal service (backend API)
  api = {
    image        = "myacr.azurecr.io/api:v1.0"
    cpu          = 0.5
    memory       = "1Gi"
    min_replicas = 1
    max_replicas = 10
    env_vars     = {}
  }
  # Worker (no ingress)
  worker = {
    image        = "myacr.azurecr.io/worker:v1.0"
    cpu          = 0.25
    memory       = "0.5Gi"
    min_replicas = 0
    max_replicas = 20
    env_vars     = { QUEUE_NAME = "orders" }
  }
}
```

## Scaling Rules

KEDA-based scaling rules can be added via Terraform `custom_scale_rule` blocks:

```hcl
# Scale on Service Bus queue depth
custom_scale_rule {
  name             = "sb-queue-scaler"
  custom_rule_type = "azure-servicebus"
  metadata = {
    queueName  = "orders"
    queueLength = "10"
  }
  authentication {
    secret_name       = "sb-connection-string"
    trigger_parameter = "connection"
  }
}
```

## Cost Estimate (dev tier)

| Resource | Approximate Monthly Cost |
|----------|--------------------------|
| Container Apps (1 replica each) | ~$5–15 |
| ACR (Basic) | ~$5 |
| Service Bus (Standard) | ~$10 |
| Key Vault | ~$5 |
| Log Analytics | ~$10 |
| **Total** | **~$35–45** |

## References

- [Microservices with Container Apps](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/serverless/microservices-with-container-apps)
- [Container Apps networking](https://learn.microsoft.com/en-us/azure/container-apps/networking)
- [KEDA scalers for Container Apps](https://keda.sh/docs/scalers/)
- [Service Bus with Container Apps](https://learn.microsoft.com/en-us/azure/container-apps/scale-app)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-app-managedenvironment 0.2.1](https://registry.terraform.io/modules/Azure/avm-res-app-managedenvironment/azurerm/0.2.1). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/container-apps-microservices/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/app/container-app 0.23.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/app/container-app/0.23.1/avm/res/app/container-app). The Container App module uses the current ARM environmentId field for the original environment and retains the service default of 100 inactive revisions.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.49 | $14.88 | $178.55 |
| Including example usage | $0.87 | $26.41 | $316.91 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
