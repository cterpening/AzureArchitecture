# Azure Digital Twins IoT Analytics

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

## Overview

Deploys an **Azure Digital Twins** instance connected to IoT Hub for device telemetry ingestion and Event Hubs for event routing and downstream analytics. Digital Twins provides a spatial intelligence graph modelling real-world environments (buildings, factories, cities).

## Architecture

```
Resource Group
├── Azure Digital Twins Instance (SystemAssigned identity)
│   └── Digital Twin Models (DTDL graphs)
├── IoT Hub (S1 SKU) — device telemetry ingestion
├── Event Hub Namespace
│   └── Event Hub — Digital Twins event routing
└── Log Analytics Workspace
```

## CAF Compliance

| Check | Status |
|-------|--------|
| Naming convention (dt-, iot-, evhns-, evh-, log-) | ✅ |
| All 6 mandatory tags | ✅ |
| System-assigned managed identity on DT | ✅ |
| Diagnostic settings → Log Analytics | ✅ |

## Usage

### Terraform

```hcl
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=myiot"
terraform -chdir=terraform apply -var="project_name=myiot"
```

### Bicep

```bash
az group create --name rg-myiot-dev --location eastus
az deployment group create \
  --resource-group rg-myiot-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=myiot
```

## Variables

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `project_name` | string | — | Project name (lowercase alphanumeric, max 12) |
| `environment` | string | `dev` | dev / staging / prod |
| `location` | string | `eastus` | Azure region |
| `iothub_sku` | string | `S1` | IoT Hub SKU (F1/S1/S2/S3) |
| `log_retention_days` | number | `30` | Log Analytics retention |
| `owner` | string | `IoT-Team` | Owner tag |
| `cost_center` | string | `Engineering` | Cost center tag |

## References

- [Azure Digital Twins documentation](https://learn.microsoft.com/en-us/azure/digital-twins/)
- [Digital Twins IoT integration](https://learn.microsoft.com/en-us/azure/digital-twins/how-to-ingest-iot-hub-data)
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py industry/azure-digital-twins/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/digital-twins/digital-twins-instance 0.5.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/digital-twins/digital-twins-instance/0.5.0/avm/res/digital-twins/digital-twins-instance).

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.DigitalTwins/digitalTwinsInstances, Microsoft.Devices/IotHubs.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.54 | $46.90 | $562.80 |
| Including example usage | $2.00 | $60.70 | $728.40 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
