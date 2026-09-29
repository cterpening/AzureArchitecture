# Azure Network Watcher

## Summary
Azure Network Watcher with NSG Flow Logs v2 and Traffic Analytics. Captures network traffic metadata to a storage account and forwards enriched analytics to Log Analytics for visualisation.

## Source
[Azure Network Watcher overview](https://learn.microsoft.com/en-us/azure/network-watcher/network-watcher-overview)

## Category
networking

## Status
✅ implemented

## Architecture Overview
A Network Watcher instance is provisioned (one per region per subscription). An NSG Flow Log v2 is configured on a sample NSG, writing Avro-formatted flow records to a Storage Account with 30-day retention. Traffic Analytics processes the flow data and surfaces it in Log Analytics within 10 minutes.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_network_watcher` | Network Watcher instance |
| `azurerm_network_watcher_flow_log` | Flow Log v2 with Traffic Analytics |
| `azurerm_network_security_group` | Sample NSG for flow log attachment |
| `azurerm_virtual_network` | Sample VNet |
| `azurerm_storage_account` | Flow log raw data storage |
| `azurerm_log_analytics_workspace` | Traffic Analytics destination |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd networking/network-watcher
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Attach the flow log to production NSGs using `network_security_group_id`
- Reduce `interval_in_minutes` to 10 (minimum) for near-real-time analytics
- Enable IP geolocation enrichment in Traffic Analytics settings
