# Architecture: Azure Digital Twins IoT Analytics

## Pattern Reference

- **Source**: [Azure Digital Twins docs](https://learn.microsoft.com/en-us/azure/digital-twins/)
- **Category**: Industry / IoT
- **Pattern ID**: #40

## Components

| Resource | Purpose | SKU |
|----------|---------|-----|
| Azure Digital Twins | Spatial intelligence graph (DTDL models) | Standard |
| IoT Hub | Device telemetry ingestion | S1 |
| Event Hub Namespace | Digital Twins event routing | Standard |
| Event Hub | Route DT property change notifications | — |
| Log Analytics Workspace | Operations log storage | PerGB2018 |

## Data Flow

```
IoT Devices
  └── IoT Hub (device telemetry)
       └── IoT Hub message routing → Azure Function / Logic App
            └── Azure Digital Twins (property updates)
                 └── Event Hub (change notifications)
                      └── Downstream analytics (Time Series Insights / ADX / Synapse)
```

## Digital Twins Modelling

- Models defined in **DTDL v2** (Digital Twins Definition Language)
- Relationships between twins represent spatial/physical connections
- Properties carry device telemetry state
- Telemetry events stream real-time measurements

## Security Design

- **Managed Identity**: System-assigned on Digital Twins instance
- **RBAC roles**: `Azure Digital Twins Data Owner` / `Azure Digital Twins Data Reader`
- **Private Endpoints**: Supported but not provisioned in base pattern
- **IoT Hub**: Device SAS keys or X.509 certificates per device

## Observability

- DT diagnostic logs: `DigitalTwinsOperation`, `EventRoutesOperation`
- IoT Hub diagnostic logs: `Connections`, `DeviceTelemetry`
- All metrics forwarded to Log Analytics

## CAF Tag Mapping

| Tag | Value |
|-----|-------|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
