# Azure IoT Hub Device Provisioning Service

## Summary
Azure IoT Hub S1 with Device Provisioning Service (DPS) linked for zero-touch device provisioning. DPS uses hashed allocation to distribute devices across linked hubs.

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
cd industry/iot-hub-dps
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add enrollment groups via `azurerm_iothub_dps_certificate`
- Link multiple IoT Hubs for geographic routing
- Add Event Hub endpoints for telemetry routing
