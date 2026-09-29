# Azure Event Hubs Capture to ADLS Gen2

## Summary
Azure Event Hubs Standard namespace with Capture enabled, streaming ingested events to Azure Data Lake Storage Gen2 in Avro format. Supports configurable capture interval and size limits.

## Source
[Event Hubs Capture overview](https://learn.microsoft.com/en-us/azure/event-hubs/event-hubs-capture-overview)

## Category
data

## Status
✅ implemented

## Architecture Overview
An Event Hubs namespace (Standard, 2 TUs) hosts an event hub with Capture enabled. Incoming events are automatically archived to an ADLS Gen2 container in Avro format using the block blob destination. A Log Analytics workspace captures archive and operational logs.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_eventhub_namespace` | Standard namespace with system identity |
| `azurerm_eventhub` | Event hub with Capture enabled |
| `azurerm_storage_account` | ADLS Gen2 (HNS enabled) |
| `azurerm_storage_data_lake_gen2_filesystem` | `capture` filesystem |
| `azurerm_log_analytics_workspace` | Centralised logging |
| `azurerm_monitor_diagnostic_setting` | Namespace diagnostics |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd data/event-hubs-capture
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Adjust `capture_interval_seconds` (60–900) and `capture_size_limit_bytes`
- Add a Spark/Databricks job to process Avro files in the capture filesystem
- Enable private endpoints on both the namespace and storage account
