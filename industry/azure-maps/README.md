# Azure Maps

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

## Summary

Azure Maps (G2 SKU) providing geospatial REST APIs for mapping, routing, geocoding, traffic, and weather. System-assigned managed identity enables RBAC-based API access without subscription keys.

## Source

[Azure Maps overview](https://learn.microsoft.com/en-us/azure/azure-maps/about-azure-maps)

## Category

`industry`

## Status

`implemented`

## Architecture Overview

```
┌────────────────────────────────────────────────────────────┐
│  Resource Group: rg-maps-dev                                │
│                                                             │
│  Azure Maps Account: maps-maps-dev (G2 SKU)                │
│   ├─ Identity: SystemAssigned                              │
│   └─ APIs: Render, Search, Route, Traffic, Timezone        │
└────────────────────────────────────────────────────────────┘
```

## Azure Maps APIs

| API | Description |
|---|---|
| Render | Map tiles, satellite imagery |
| Search | Geocoding, reverse geocoding, POI search |
| Route | Turn-by-turn routing, matrix routing |
| Traffic | Real-time traffic flow and incidents |
| Timezone | Timezone lookup by location |
| Weather | Current conditions, forecasts |

## Pricing tier

Both templates accept G2. Microsoft retired Gen1 S0 and S1 on September 15, 2026. Review legacy variable files before planning an existing account. [Microsoft tier guidance](https://learn.microsoft.com/en-us/azure/azure-maps/how-to-manage-pricing-tier)

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep

## Usage

### Terraform

```bash
cd industry/azure-maps/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

## Security Considerations

- Use RBAC (`Azure Maps Data Reader`) instead of subscription keys for applications
- System-assigned identity enables server-to-service calls without credentials
- Rotate subscription keys regularly if used for legacy clients

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py industry/azure-maps/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/maps/account 0.2.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/maps/account/0.2.2/avm/res/maps/account).

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Maps/accounts.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
