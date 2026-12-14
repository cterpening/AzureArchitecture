# Pattern #100 — Connected Factory / Industry 4.0

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

## Overview

Deploys an **Industrial IoT (IIoT) connected factory architecture** integrating Azure IoT Hub for device telemetry ingestion, Azure Digital Twins for spatial/physical model representation, Event Hubs for downstream event streaming, and Blob Storage for raw telemetry archival.

The [OPC UA gateway](edge/README.md) reads industrial measurements, buffers them on disk while disconnected, and replays them to Event Hubs and a private Blob archive.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Logical container |
| Log Analytics Workspace | `log-<project>-<suffix>` | Centralised monitoring |
| Storage Account | `st<project><suffix>` | IoT telemetry archive |
| Storage Container | `iot-data` | JSON-encoded device messages |
| IoT Hub | `iot-<project>-<suffix>` | S1 device connectivity hub |
| Digital Twins | `dt-<project>-<suffix>` | Factory floor digital model |
| Event Hubs Namespace | `evhns-<project>-<suffix>` | Downstream event streaming |
| Event Hub | `iot-events` | 4-partition event fan-out |
| Diagnostic Setting | `diag-iot-<suffix>` | IoT Hub log/metric forwarding |

## Prerequisites

- Azure subscription with Contributor access
- Resource providers `Microsoft.Devices`, `Microsoft.DigitalTwins`, `Microsoft.EventHub` registered
- Terraform >= 1.3 or Azure CLI / Bicep toolchain

## Usage — Terraform

```hcl
module "connected_factory" {
  source       = "./industry/connected-factory-iiot/terraform"
  project_name = "factory01"
  environment  = "prod"
  location     = "eastus"
  owner        = "ot-team"
  cost_center  = "CC-5001"
}
```

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=factory01" -var="owner=ot-team" -var="cost_center=CC-5001"
terraform -chdir=terraform apply
```

## Usage — Bicep

```bash
az group create --name rg-factory01-prod --location eastus
az deployment group create \
  --resource-group rg-factory01-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=factory01 owner=ot-team costCenter=CC-5001
```

## Variables

| Name | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name (max 14, lowercase alphanumeric) |
| `environment` | string | `dev` | Environment (dev/staging/prod) |
| `location` | string | `eastus` | Azure region |
| `log_retention_days` | number | `30` | Log Analytics retention (days) |
| `owner` | string | — | Owner tag value |
| `cost_center` | string | — | Cost centre tag value |
| `tags` | map(string) | `{}` | Additional tags |

## Outputs

| Name | Description |
|---|---|
| `resource_group_name` | Resource group name |
| `iothub_hostname` | IoT Hub hostname |
| `digital_twins_endpoint` | Digital Twins host name |
| `storage_account_name` | Storage account name |
| `log_analytics_workspace_id` | Log Analytics workspace resource ID |

## IoT Hub Routing

Device messages are routed to the `storage-endpoint` (Azure Blob Storage) via the `storage-route`. Messages are batched every 60 seconds or when the chunk reaches 300 MB, whichever comes first, encoded as JSON.

## Digital Twins Integration

After deployment, register DTDL (Digital Twins Definition Language) models to represent factory floor assets (machines, lines, zones). Use the Digital Twins REST API or SDK to create twin instances and relationships mapping the physical factory topology.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.54 | $46.90 | $562.80 |
| Including example usage | $2.00 | $60.93 | $731.21 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- IoT Hub S1: ~$25/month per unit (400,000 messages/day)
- Digital Twins: ~$0.20 per 1M operations
- Event Hubs Standard (1 TU): ~$10/month
- Storage Standard LRS: ~$0.018/GB/month

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py industry/connected-factory-iiot/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/digital-twins/digital-twins-instance 0.5.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/digital-twins/digital-twins-instance/0.5.0/avm/res/digital-twins/digital-twins-instance).

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.DigitalTwins/digitalTwinsInstances, Microsoft.Devices/IotHubs.
