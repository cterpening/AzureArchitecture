# Azure Data Explorer (Kusto) Analytics

## Summary

Implements the [Azure Data Explorer (ADX/Kusto)](https://learn.microsoft.com/en-us/azure/data-explorer/data-explorer-overview) analytics pattern — a fast, fully managed data analytics service for real-time and exploratory analytics on large volumes of streaming and batch data. Includes Event Hub streaming ingest, ADLS Gen2 blob storage, and dual databases with hot/cold cache tiers.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-data-explorer-interactive-analytics>
- **Article Title**: Interactive analytics with Azure Data Explorer

## Category

`data`

## Status

✅ implemented

## Architecture Overview

- **ADX Cluster** — Dev SKU for sandbox, easily upgradable to Standard_D11_v2 for production
- **`telemetry` database** — 7-day hot cache, 31-day retention (IoT/metrics workloads)
- **`logs` database** — 3-day hot cache, 14-day retention (log analytics workloads)
- **Event Hub Standard** — `telemetry-ingest` hub for streaming ingest (4 partitions, 1-day retention)
- **ADLS Gen2** — blob ingestion source and continuous export target
- **Managed identity RBAC** — `Azure Event Hubs Data Receiver` and `Storage Blob Data Contributor` for ADX cluster identity

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| ADX Cluster | `adx<project><env><suffix>` | Dev SKU, streaming enabled |
| Database: telemetry | `telemetry` | 7d hot / 31d soft |
| Database: logs | `logs` | 3d hot / 14d soft |
| Event Hub Namespace | `evhns-<project>-<env>-<suffix>` | Standard 1 CU |
| Storage Account | `stadx<project><suffix>` | ADLS Gen2 |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Terraform ≥ 1.0, Azure CLI ≥ 2.50
- `Microsoft.Kusto`, `Microsoft.EventHub`, `Microsoft.Storage` providers registered

## Usage — Terraform

```bash
cd data/azure-data-explorer
terraform init
terraform plan -var="project_name=myadx" -var="environment=dev"
terraform apply -var="project_name=myadx" -var="environment=dev"
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `kusto_sku` | `Dev(No SLA)_Standard_D11_v2` | Use `Standard_D11_v2` for production |
| `kusto_capacity` | `1` | Node count |

## Security Considerations

- ADX cluster managed identity: `Azure Event Hubs Data Receiver` + `Storage Blob Data Contributor`
- Streaming ingest enabled; disable for batch-only workloads
- Diagnostic: SucceededIngestion + FailedIngestion logs for pipeline monitoring

## Cost Considerations

- Dev SKU: ~$40–60/month (1 node, no SLA)
- Standard D11_v2 (2 vCores): ~$200/month per node
- Storage: ~$0.02/GB/month

## Known Gaps

- ADX to Log Analytics data export not configured
- Event Hub data connection (ADX → Event Hub ingestion) not wired — add `azurerm_kusto_eventhub_data_connection`
- Dashboards and KQL queries not included
