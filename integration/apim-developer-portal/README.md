# Azure API Management with Developer Portal

> **Source**: [Azure Architecture Center — API Management landing zone accelerator](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/integration/app-gateway-internal-api-management-function)
> **Category**: Integration
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

This pattern deploys **Azure API Management** with the Developer Portal, App Insights integration, Key Vault for certificate/secret management, and a sample Echo API with product configuration. APIM acts as the central API gateway — handling auth, rate limiting, transformation, and developer onboarding.

## Architecture

```
┌───────────────────────────────────────────────────────────────────────┐
│ Resource Group: rg-<project>-<env>-<suffix>                           │
│                                                                       │
│  ┌─────────────────────────────────────────────────────────────────┐ │
│  │                    Azure API Management                         │ │
│  │                                                                 │ │
│  │  Gateway URL:   https://apim-*.azure-api.net                    │ │
│  │  Portal URL:    https://apim-*.developer.azure-api.net          │ │
│  │                                                                 │ │
│  │  ┌──────────────────┐  ┌──────────────────────────────────┐    │ │
│  │  │  Products         │  │  APIs                            │    │ │
│  │  │  • Starter        │  │  • Echo API (demo)               │    │ │
│  │  │  (subscription    │  │    POST /echo                    │    │ │
│  │  │   required)       │  │                                  │    │ │
│  │  └──────────────────┘  └──────────────────────────────────┘    │ │
│  │                                                                 │ │
│  │  ┌──────────────────────────────────────────────────────────┐  │ │
│  │  │  App Insights Logger — all gateway requests traced        │  │ │
│  │  └──────────────────────────────────────────────────────────┘  │ │
│  └─────────────────────────────────────────────────────────────────┘ │
│                                                                       │
│  ┌─────────────────┐  ┌────────────────────┐  ┌──────────────────┐  │
│  │  Key Vault       │  │  Storage Account   │  │  Log Analytics + │  │
│  │  (certs/secrets) │  │  (portal media)    │  │  App Insights    │  │
│  └─────────────────┘  └────────────────────┘  └──────────────────┘  │
│                                                                       │
│  ┌──────────────────────────────────────────────────────────────────┐│
│  │  User-Assigned Managed Identity — KV Secrets User, Cert User     ││
│  └──────────────────────────────────────────────────────────────────┘│
└───────────────────────────────────────────────────────────────────────┘
```

## Resources Deployed

| Resource | Type | Purpose |
|----------|------|---------|
| API Management | `azurerm_api_management` | API gateway + developer portal |
| APIM Logger | `azurerm_api_management_logger` | App Insights tracing |
| Echo API | `azurerm_api_management_api` | Demo API |
| Starter Product | `azurerm_api_management_product` | Developer subscription tier |
| Key Vault | `azurerm_key_vault` | Certificates & named values |
| Storage Account | `azurerm_storage_account` | Developer portal media |
| App Insights | `azurerm_application_insights` | Request tracing |
| Log Analytics | `azurerm_log_analytics_workspace` | Gateway logs |
| User Identity | `azurerm_user_assigned_identity` | Secretless auth |

## CAF Compliance

- **Naming**: `apim-`, `kv-`, `log-`, `appi-`, `id-`
- **Tagging**: 6 mandatory tags — `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`
- **Identity**: User-assigned managed identity for Key Vault access
- **Key Vault**: RBAC auth + purge protection + soft-delete
- **Monitoring**: APIM gateway logs and metrics → Log Analytics

## Prerequisites

> **Note**: APIM Developer SKU deployments take 30–45 minutes. Plan accordingly.

- Azure subscription
- Unique publisher email address
- `terraform` ≥ 1.0 or `az` CLI ≥ 2.50

## Deployment — Terraform

```bash
cd integration/apim-developer-portal

cp terraform.tfvars.example terraform.tfvars
# Edit: set publisher_name, publisher_email

terraform init
terraform plan -out=tfplan
terraform apply tfplan
# Allow 30-45 minutes for APIM deployment
```

## Deployment — Bicep

```bash
az group create --name rg-apimdev-dev --location eastus

az deployment group create \
  --resource-group rg-apimdev-dev \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.example.json \
  --parameters publisherEmail=admin@yourorg.com
```

## Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `apim_sku` | `Developer` | `Developer` (no SLA) \| `Basic` \| `Standard` \| `Premium` |
| `publisher_name` | `My Organisation` | Shown in developer portal |
| `publisher_email` | `admin@example.com` | Notification address |
| `virtual_network_type` | `None` | `None` \| `External` \| `Internal` |

## SKU Comparison

| SKU | Use Case | SLA | VNet | Monthly Cost |
|-----|----------|-----|------|-------------|
| Developer | Dev/test | No | Yes | ~$50 |
| Basic | Low-traffic prod | 99.95% | No | ~$140 |
| Standard | Mid-tier prod | 99.95% | No | ~$700 |
| Premium | Enterprise + geo | 99.99% | Yes | ~$2,800+ |
| Consumption | Serverless / low volume | 99.95% | No | Pay-per-call |

## Adding APIs

```bash
# Import OpenAPI spec
az apim api import \
  --resource-group rg-apimdev-dev \
  --service-name apim-apimdev-dev-<suffix> \
  --specification-format OpenApi \
  --specification-path api-spec.yaml \
  --api-id my-api \
  --path /my-api
```

## References

- [APIM overview](https://learn.microsoft.com/en-us/azure/api-management/api-management-key-concepts)
- [Developer portal](https://learn.microsoft.com/en-us/azure/api-management/api-management-howto-developer-portal)
- [APIM landing zone accelerator](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/integration/app-gateway-internal-api-management-function)
- [Policies reference](https://learn.microsoft.com/en-us/azure/api-management/api-management-policies)

---
*Made with IBM Bob — Azure Architecture Accelerator*
