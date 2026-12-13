# Azure Defender for IoT

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

## Summary
Azure Defender for IoT (Microsoft Defender for IoT) security solution enabled on an IoT Hub, with all security recommendations active and raw events exported to Log Analytics.

## Source
[Microsoft Defender for IoT overview](https://learn.microsoft.com/en-us/azure/defender-for-iot/organizations/overview)

## Category
security

## Status
✅ implemented

## Architecture Overview
An IoT Security Solution is attached to an IoT Hub S1. Defender continuously monitors IoT Hub messages, device twins, and module metadata for anomalies. All 15 built-in recommendations are enabled. Events are exported to Log Analytics for 90-day retention.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_iothub` | IoT Hub S1 (1 unit) |
| `azurerm_iot_security_solution` | Defender for IoT security solution |
| `azurerm_log_analytics_workspace` | 90-day security log retention |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd security/defender-for-iot/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add additional IoT Hubs to `iothub_ids` for multi-hub coverage
- Configure alerts in Defender for Cloud to trigger Logic Apps
- Enable Sentinel data connector for SIEM integration

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py security/defender-for-iot/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/devices/iot-hub 0.4.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/devices/iot-hub/0.4.0/avm/res/devices/iot-hub). The starter keeps SAS authentication for devices, modules and IoT Hub services. When omitted, the module selects TLS 1.2, the public endpoint and unrestricted outbound connectivity.

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Security/iotSecuritySolutions, Microsoft.Devices/IotHubs.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.82 | $25.00 | $300.00 |
| Including example usage | $1.28 | $38.80 | $465.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
