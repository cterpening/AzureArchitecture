# Azure Network Watcher

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
Azure Network Watcher with virtual network flow logs and optional Traffic Analytics. Captures network traffic metadata to a storage account and forwards enriched analytics to Log Analytics for visualisation.

## Source
[Azure Network Watcher overview](https://learn.microsoft.com/en-us/azure/network-watcher/network-watcher-overview)

## Category
networking

## Status
✅ implemented

## Architecture Overview
A Network Watcher instance is provisioned (one per region per subscription). The flow log records traffic from the sample virtual network in Azure Storage. Enabling monitoring adds Traffic Analytics and its Log Analytics workspace.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_network_watcher` | Network Watcher instance |
| `azurerm_network_watcher_flow_log` | Flow Log v2 with Traffic Analytics |
| `azurerm_network_security_group` | Sample NSG for existing legacy targets |
| `azurerm_virtual_network` | Sample VNet |
| `azurerm_storage_account` | Flow log raw data storage |
| `azurerm_log_analytics_workspace` | Traffic Analytics destination |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd networking/network-watcher
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=terraform init && terraform -chdir=terraform validate && terraform -chdir=terraform plan
```

## Customisation
- Terraform uses AzureRM 4.58 or later in the 4.x series. Set `ARM_SUBSCRIPTION_ID` for a live plan and run `terraform -chdir=terraform init -upgrade` when moving from 3.x.
- For an existing NSG flow log, set `use_existing_nsg_flow_log = true` before upgrading. Review the migration plan before switching targets. [Microsoft migration guide](https://learn.microsoft.com/azure/network-watcher/nsg-flow-logs-migrate)
- Reduce `interval_in_minutes` to 10 (minimum) for near-real-time analytics
- Enable IP geolocation enrichment in Traffic Analytics settings

Azure Monitor lists diagnostics for Network Watcher connection monitors. The regional Network Watcher uses the flow log and Traffic Analytics for traffic data. An initial upgrade plan may remove the old watcher-level diagnostic setting. [Azure Monitor resource reference](https://learn.microsoft.com/azure/azure-monitor/reference/metrics-index)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/network-watcher/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/network-watcher 0.5.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/network-watcher/0.5.1/avm/res/network/network-watcher).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-res-network-networkwatcher 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-network-networkwatcher/azurerm/0.4.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.03 | $168.41 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
