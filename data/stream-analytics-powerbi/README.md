# Azure Stream Analytics + Power BI Real-Time Dashboard

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Real-time streaming analytics pipeline using Azure Stream Analytics to process events from Azure Event Hubs, apply windowed aggregations, and output results to Blob Storage for downstream Power BI reporting and archival.

## Source

[Azure Stream Analytics overview](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-introduction)

## Category

`data`

## Implementation Status

✅ Implemented — Terraform + Bicep

## Architecture Overview

- **Event Hubs** — real-time ingestion of IoT/telemetry events
- **Stream Analytics Job** — windowed aggregation (30-second tumbling window) with compatibility level 1.2
- **Blob Storage Output** — archived results in JSON format, partitioned by date/time
- **Log Analytics** — execution and authoring diagnostics

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_eventhub_namespace` | Standard namespace for event ingestion |
| `azurerm_eventhub` (asa-input) | Input stream |
| `azurerm_eventhub_consumer_group` | Dedicated ASA consumer group |
| `azurerm_stream_analytics_job` | Streaming analytics engine |
| `azurerm_stream_analytics_stream_input_eventhub` | Event Hub input binding |
| `azurerm_stream_analytics_output_blob` | Blob Storage output binding |
| `azurerm_storage_account` | JSON output sink |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Prerequisites

- Azure subscription
- Terraform >= 1.0, AzureRM provider 5.16.0
- Power BI workspace (for PBI output — configured post-deploy via portal)

## Usage

```bash
cd data/stream-analytics-powerbi/terraform
terraform init
terraform apply -var="project_name=myproj" -var="environment=dev"
```

After deployment, start the ASA job from the Azure portal or CLI:

```bash
az stream-analytics job start --name <job-name> --resource-group <rg-name> --output-start-mode JobStartTime
```

## Sample ASA Query

```sql
SELECT
  System.Timestamp() AS WindowEnd,
  deviceId,
  COUNT(*) AS EventCount,
  AVG(CAST(temperature AS FLOAT)) AS AvgTemperature,
  MAX(CAST(temperature AS FLOAT)) AS MaxTemperature
INTO [BlobOutput]
FROM [EventHubInput] TIMESTAMP BY EventEnqueuedUtcTime
GROUP BY
  deviceId,
  TumblingWindow(second, 30)
```

## Customization

- Add Power BI output by configuring an `azurerm_stream_analytics_output_powerbi` resource
- Increase `streaming_units` for higher throughput (1, 3, 6, or multiples of 6)
- Add reference data input from Blob Storage for dimension enrichment

## Operational Considerations

- ASA jobs must be started manually after deployment
- Compatibility level 1.2 enables the latest SQL features and built-in functions
- Late arrival policy set to 60 seconds; out-of-order tolerance is 50 seconds

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.64 | $262.80 | $3,153.60 |
| Including example usage | $9.10 | $276.83 | $3,322.01 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- ASA billed per streaming unit-hour
- Event Hubs Standard: ~$0.015/TU/hour
- Blob output storage at standard LRS rates

## Security Considerations

- ASA uses connection string auth to Event Hub (consider MSI in production)
- Storage output uses access key (consider MSI role assignment in production)
- All services use TLS 1.2+

## Known Gaps

- Power BI output requires OAuth — not configurable via Terraform (portal only)
- MSI-based input/output auth not included in this baseline

## Next Steps

- Configure Power BI output via portal and connect to streaming dataset
- Switch to MSI authentication for Event Hub input
- Add anomaly detection functions (AnomalyDetection_SpikeAndDip)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-eventhub-namespace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventhub-namespace/azurerm/0.2.0). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/stream-analytics-powerbi/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-hub/namespace 0.15.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-hub/namespace/0.15.3/avm/res/event-hub/namespace). For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Check the parent storage account ARM ID for each container in the plan. Check each Event Hub’s namespace ARM ID, partition count, and retention in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
