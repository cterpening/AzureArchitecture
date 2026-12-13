# Azure IoT Hub Device Provisioning Service

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

## Summary
Azure IoT Hub S1 with Device Provisioning Service (DPS) linked for zero-touch device provisioning. DPS uses hashed allocation to distribute devices across linked hubs.

The [IoT Edge image inference guide](inference/README.md) deploys a versioned ONNX camera classifier with disconnected operation and feedback through the hub.

## Source
[IoT Hub Device Provisioning Service overview](https://learn.microsoft.com/en-us/azure/iot-dps/about-iot-dps)

## Category
industry

## Status
✅ implemented

## Architecture Overview
An IoT Hub (S1) serves as the target hub. A DPS instance is configured with hashed allocation policy and linked to the IoT Hub. Devices use DPS enrollment groups to self-provision without manual registration.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_iothub` | IoT Hub S1 (1 unit) |
| `azurerm_iothub_dps` | DPS with hashed allocation, linked hub |
| `azurerm_log_analytics_workspace` | Platform logging |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd industry/iot-hub-dps/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add enrollment groups via `azurerm_iothub_dps_certificate`
- Link multiple IoT Hubs for geographic routing
- Add Event Hub endpoints for telemetry routing

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py industry/iot-hub-dps/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/devices/iot-hub 0.4.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/devices/iot-hub/0.4.0/avm/res/devices/iot-hub). The starter keeps SAS authentication for devices, modules and IoT Hub services. When omitted, the module selects TLS 1.2, the public endpoint and unrestricted outbound connectivity.

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Devices/IotHubs, Microsoft.Devices/provisioningServices.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.82 | $25.00 | $300.00 |
| Including example usage | $1.31 | $39.80 | $477.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
