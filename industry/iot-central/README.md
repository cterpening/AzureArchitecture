# Azure IoT Central Application

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Existing applications only. Azure closed new IoT Central application creation on September 23, 2026. Existing applications can run through September 20, 2029. For a new solution, plan for IoT Hub device connectivity and provisioning, and select analytics and visualization separately. [Microsoft transition guide](https://learn.microsoft.com/en-us/azure/iot-central/core/iot-central-evolution)

## Summary

Azure IoT Central (ST1 SKU) — fully managed IoT SaaS application with built-in device management, dashboards, rules, and data export. The templates describe an existing IoT Central application with a system-assigned identity. No IoT Hub, Stream Analytics, or custom infrastructure required.

## Source

[Azure IoT Central overview](https://learn.microsoft.com/en-us/azure/iot-central/core/overview-iot-central)

## Category

`industry`

## Status

`implemented`

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-iotcentral-dev                                    │
│                                                                       │
│  IoT Central Application: iotc-iotcentral-dev (ST1)                  │
│   URL: https://iotcentral-dev-sandbox.azureiotcentral.com             │
│   Identity: SystemAssigned                                            │
│                                                                       │
│  Built-in (managed by IoT Central):                                   │
│   ├─ Device registry + connection management                          │
│   ├─ Device templates (PnP models)                                    │
│   ├─ Real-time dashboards                                             │
│   ├─ Rules + actions engine                                           │
│   └─ Data export (Event Hubs, Service Bus, Blob)                     │
└──────────────────────────────────────────────────────────────────────┘
```

## IoT Central SKUs

For an existing application, [Azure IoT Central pricing](https://azure.microsoft.com/en-us/pricing/details/iot-central/) depends on active device time and message overages. Each application includes two free devices.

| SKU | Messages per full device-month | Included messages for two free devices |
|---|---:|---:|
| ST0 | 400 | 800 |
| ST1 (default) | 5,000 | 10,000 |
| ST2 | 30,000 | 60,000 |

Use each hour's peak active-device count. A registered device counts after its first connection and continues to count until removed. The application earns its shared message allowance hourly, including the free devices' allocation. Count messages in 4 KB increments, so a 4.5 KB message counts twice. Price usage above the earned allowance and reset the balance each billing period.

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- Match `subdomain`, application name, SKU and resource group to the existing IoT Central application.
- `Microsoft.IoTCentral` provider registered

## Reviewing an existing application

Use the backend and resource addresses that already own the application and its resource group. If the estate predates Terraform, import those existing resources into a backed-up state before planning. Review any proposed creation or replacement against the service restriction.

### Terraform

```bash
cd industry/iot-central/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
```

## Customization

- Change `sku` to `ST2` for higher message volumes
- Add device templates, dashboards, and rules via IoT Central UI or REST API
- Configure data export to Event Hubs or Blob Storage for downstream analytics

## Security Considerations

- IoT Central uses SAS tokens or X.509 certificates for device authentication
- System-assigned identity enables data export to Azure services without credentials
- Built-in RBAC: Administrator, Builder, Operator roles

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.IoTCentral/iotApps.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.IoTCentral/iotApps.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
