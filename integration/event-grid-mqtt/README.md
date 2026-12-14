# Azure Event Grid MQTT Namespace — IoT Messaging Pattern

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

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
cd integration/event-grid-mqtt/terraform
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep

Run this example from the starter folder containing this README.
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

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-eventhub-namespace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventhub-namespace/azurerm/0.2.0). After initialization, run `python scripts/avm_terraform_plans.py integration/event-grid-mqtt/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

The AVM configures the downstream Event Hubs namespace. The native template retains the MQTT broker settings. The starter references a namespace topic without provisioning it or a forwarding subscription, so delivery from MQTT to Event Hubs requires additional routing.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/event-grid-mqtt/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-hub/namespace 0.15.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-hub/namespace/0.15.3/avm/res/event-hub/namespace). For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.72 | $21.90 | $262.80 |
| Including example usage | $1.17 | $35.70 | $428.40 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
