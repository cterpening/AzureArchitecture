# Azure Defender for IoT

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
cd security/defender-for-iot
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add additional IoT Hubs to `iothub_ids` for multi-hub coverage
- Configure alerts in Defender for Cloud to trigger Logic Apps
- Enable Sentinel data connector for SIEM integration
