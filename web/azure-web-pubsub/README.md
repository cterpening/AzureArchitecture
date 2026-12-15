# Azure Web PubSub

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Azure Web PubSub service providing real-time bidirectional WebSocket messaging at scale, without managing any WebSocket servers. Includes a default hub with event handler integration, system-assigned managed identity, and diagnostic settings for connectivity and messaging logs.

## Source

[Azure Web PubSub overview](https://learn.microsoft.com/en-us/azure/azure-web-pubsub/overview)

## Category

`web`

## Status

`implemented`

## Architecture Overview

```
┌────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-webpubsub-dev                                   │
│                                                                     │
│  Azure Web PubSub: wps-webpubsub-dev (Free_F1)                     │
│   ├─ Identity: SystemAssigned                                       │
│   └─ Hub: default                                                   │
│       ├─ Anonymous connections: denied                              │
│       └─ Event handler → https://placeholder.../api/webpubsub      │
│           Events: connect, connected, disconnected, *user events   │
└────────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| Web PubSub Service | `wps-{workload}-{env}` | Free_F1 SKU |
| Default Hub | `default` | Anonymous connections denied |

## SKU Comparison

| Feature | Free_F1 | Standard_S1 |
|---|---|---|
| Connections | 20 concurrent | 1,000 per unit |
| Included outbound messages per unit per day | 20,000 | 1,000,000, then paid overage |
| SLA | None | 99.9% |
| Private Endpoint | ❌ | ✅ |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- `Microsoft.SignalRService` resource provider registered
- Post-deploy: update event handler URL to real backend endpoint

## Usage

### Terraform

```bash
cd web/azure-web-pubsub/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az deployment group create \
  --resource-group rg-webpubsub-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=webpubsub
```

## Client Connection (JavaScript)

```javascript
const { WebPubSubClient } = require("@azure/web-pubsub-client");

const client = new WebPubSubClient(
  "wss://wps-webpubsub-dev.webpubsub.azure.com/client/hubs/default",
  { protocol: { name: "json.reliable.webpubsub.azure.v1" } }
);

await client.start();
client.on("message", (e) => console.log(e.data));
await client.sendToGroup("myGroup", "Hello!", "text");
```

## Customization

- Upgrade to `Standard_S1` for production (SLA, Private Endpoint, higher limits)
- Add more hubs for different application domains (`azurerm_web_pubsub_hub`)
- Replace placeholder event handler URL with real Azure Function or App Service endpoint
- Configure `event_listen` (for pub/sub without server) instead of `event_handler` for simple broadcast

## Operational Considerations

- Connections are billed per concurrent connection for Standard SKU
- Use `ClientAccessToken` issued server-side to authenticate WebSocket clients
- Monitor active connections, message count, and error rate via Azure Monitor
- Connection strings contain credentials — use managed identity where possible

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


The default Free_F1 unit permits 20 concurrent connections and 20,000 messages per day. [Standard_S1 pricing](https://azure.microsoft.com/en-us/pricing/details/web-pubsub/) covers up to 1,000 concurrent connections per unit and includes one million outbound messages per full unit-day. Budget for allocated unit time and any daily message overage.

[Azure meters outbound traffic](https://learn.microsoft.com/en-us/azure/azure-web-pubsub/concept-billing-model) in 2 KB increments. Count each copy sent to a recipient and any traffic sent to an upstream service. For example, a 4 KB broadcast to ten clients counts as 20 messages for the client deliveries alone.

## Security Considerations

- Anonymous connections disabled — all clients must present a valid JWT access token
- System-assigned identity enables server-to-service calls without stored credentials
- Use Private Endpoint (Standard SKU) to restrict access to VNet in production
- Rotate access keys regularly or use managed identity exclusively

## Known Gaps / Post-Deploy Steps

- Event handler URL is a placeholder — replace with real backend endpoint
- Private Endpoint not included — add for production network isolation
- Client token issuance endpoint (server-side) not included

## Next Steps

- Replace placeholder event handler with Azure Functions backend
- Issue `ClientAccessToken` from server to authenticate WebSocket clients
- Configure Private Endpoint for production VNet isolation

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-signalrservice-webpubsub 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-signalrservice-webpubsub/azure/0.2.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/azure-web-pubsub/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/signal-r-service/web-pub-sub 0.7.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/signal-r-service/web-pub-sub/0.7.2/avm/res/signal-r-service/web-pub-sub). The service preserves the original authentication options. The module starts with an empty resource-log category list unless the starter specifies logging.
