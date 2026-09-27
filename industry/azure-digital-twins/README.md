# Azure Digital Twins IoT Analytics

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
terraform init
terraform plan -var="project_name=myiot"
terraform apply -var="project_name=myiot"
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
