# Event Hubs Kafka Endpoint — Kafka-Compatible Streaming

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The [Qlik Replicate pilot](mainframe-cdc/qlik/) checks a Db2 full load, change messages and recovery through the Kafka endpoint.

The [Precisely Connect pilot](mainframe-cdc/precisely/) compares Db2 transaction contents and balances with a durable receiver, and checks the publisher's restart bookmark.

## Summary

Azure Event Hubs with Kafka endpoint enabled, providing a Kafka-compatible streaming platform without running Kafka clusters. Includes capture to Azure Storage (Avro), schema registry, consumer groups, and Log Analytics diagnostics.

## Source

[Use Event Hubs from Apache Kafka applications](https://learn.microsoft.com/en-us/azure/event-hubs/event-hubs-for-kafka-ecosystem-overview)

## Category

`data`

## Implementation Status

✅ Implemented — Terraform + Bicep

## Architecture Overview

- **Event Hubs Namespace** (Standard, Kafka-enabled) — acts as Kafka broker at port 9093 (SASL_SSL)
- **Event Hubs** — `telemetry` (with Capture) and `orders` streams
- **Schema Registry** — Avro schema group with Forward compatibility
- **Capture** — automatic archiving of event data to Azure Blob Storage in Avro format
- **Log Analytics** — operational and archive log diagnostics

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_eventhub_namespace` | Kafka-compatible broker namespace |
| `azurerm_eventhub` (telemetry) | High-volume telemetry stream with capture |
| `azurerm_eventhub` (orders) | Order events stream |
| `azurerm_eventhub_consumer_group` × 2 | Isolated consumer groups per hub |
| `azurerm_eventhub_namespace_schema_group` | Avro schema enforcement |
| `azurerm_storage_account` | Capture destination (Avro files) |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Prerequisites

- Azure subscription
- Terraform >= 1.0, AzureRM provider 5.16.0

## Usage

```bash
cd data/event-hubs-kafka/terraform
terraform init
terraform apply -var="project_name=myproj" -var="environment=dev"
```

## Kafka Connection

Kafka clients connect using:

- **Bootstrap server**: `<namespace>.servicebus.windows.net:9093`
- **Security protocol**: `SASL_SSL`
- **SASL mechanism**: `PLAIN`
- **Username**: `$ConnectionString`
- **Password**: connection string from the namespace

## Customization

- Increase `throughput_units` and enable `auto_inflate_enabled` for production workloads
- Add more event hubs for additional topics
- Enable private endpoint for VNet isolation

## Operational Considerations

- Capture files arrive within 300 seconds or 300MB (whichever comes first)
- Consumer groups provide isolation between different downstream processors
- Schema Registry enforces schema compatibility across producers

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $3.12 | $94.90 | $1,138.80 |
| Including example usage | $3.58 | $108.93 | $1,307.21 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Standard tier: ~$0.015/throughput unit/hour + ingress fees
- Capture: additional cost per GB archived

## Security Considerations

- All connections require TLS 1.2
- Kafka SASL/PLAIN uses connection strings as credentials
- Use Managed Identity with `Azure Event Hubs Data Sender/Receiver` roles in production

## Known Gaps

- MSI-based Kafka authentication (OAuth) not configured — uses connection string auth
- Private endpoint not included in this baseline

## Next Steps

- Switch to MSI OAuth token authentication for Kafka producers/consumers
- Add VNet integration and private DNS zone
- Configure dead-letter handling via separate event hub

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-eventhub-namespace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventhub-namespace/azurerm/0.2.0). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/event-hubs-kafka/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-hub/namespace 0.15.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-hub/namespace/0.15.3/avm/res/event-hub/namespace). For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Check the parent storage account ARM ID for each container in the plan. Check each Event Hub’s namespace ARM ID, partition count, and retention in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
