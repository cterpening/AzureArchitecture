# Azure Event Grid MQTT Namespace — IoT Messaging Pattern

## Overview
Azure Event Grid MQTT Namespace provides a fully-managed MQTT v3.1.1 and v5.0 broker for IoT device messaging. This pattern deploys a namespace with topic spaces, client groups, permission bindings, and Event Hubs for downstream telemetry processing.

## Architecture

```
IoT Devices (MQTT v3.1.1 / v5.0)
         │
         ▼
┌─────────────────────────────────────────────────────────────────┐
│  Event Grid Namespace (MQTT Broker)                             │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │  Client Group: cg-devices                               │    │
│  │  Topic Space: ts-device-publish  (devices/+/telemetry/) │    │
│  │  Topic Space: ts-device-subscribe (devices/+/commands/) │    │
│  │  Permission Binding: Publisher → publish space          │    │
│  │  Permission Binding: Subscriber → subscribe space       │    │
│  └─────────────────────────────────────────────────────────┘    │
│                         │ Route events                          │
└─────────────────────────┼───────────────────────────────────────┘
                          ▼
               Event Hubs (evh-telemetry)
               4 partitions, Standard tier
                          │
               Stream Analytics / Functions / Spark
```

## Components

| Resource | Purpose |
|---|---|
| Event Grid Namespace | MQTT broker with topic spaces configuration |
| Client Group | Named group of authenticated devices with attribute filter |
| Topic Space (publish) | `devices/+/telemetry/#` — device telemetry |
| Topic Space (subscribe) | `devices/+/commands/#` — cloud-to-device commands |
| Permission Binding (Publisher) | Grants cg-devices publish access |
| Permission Binding (Subscriber) | Grants cg-devices subscribe access |
| Event Hubs Namespace + Hub | Downstream telemetry event stream |
| Log Analytics Workspace | Diagnostic log aggregation |

## CAF Naming
- Event Grid Namespace: `evgns-eg-mqtt-<env>`
- Event Hubs Namespace: `evhns-eg-mqtt-<env>`
- Log Analytics: `law-eg-mqtt-<env>`

## Deployment

### Terraform
```bash
cd integration/event-grid-mqtt
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep
```bash
az deployment group create \
  --resource-group rg-eg-mqtt-prod \
  --template-file bicep/main.bicep \
  --parameters environment=prod
```

## Post-Deploy: Register MQTT Clients
```bash
az eventgrid namespace client create \
  --resource-group rg-eg-mqtt-prod \
  --namespace-name evgns-eg-mqtt-prod \
  --client-name device-001 \
  --authentication-name device-001 \
  --client-certificate-authentication '{"validationScheme":"ThumbprintMatch","allowedThumbprints":["<thumbprint>"]}'
```

## Tags Applied
| Tag | Value |
|---|---|
| Environment | prod |
| Workload | event-grid-mqtt |
| ManagedBy | Terraform / Bicep |
| Owner | platform-team@example.com |
| CostCenter | CC-IOT-001 |
| DataClassification | Internal |
