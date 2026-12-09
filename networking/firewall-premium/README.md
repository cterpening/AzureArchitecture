# Azure Firewall Premium

## Summary
Azure Firewall Premium with Intrusion Detection and Prevention System (IDPS) in Alert mode. Includes Premium Firewall Policy, diagnostic settings for all rule categories, and VNet deployment with management subnet.

## Source
[Azure Firewall Premium overview](https://learn.microsoft.com/en-us/azure/firewall/premium-features)

## Category
networking

## Status
✅ implemented

## Architecture Overview
An Azure Firewall Premium is deployed in a dedicated VNet with `AzureFirewallSubnet` and `AzureFirewallManagementSubnet`. The Premium Firewall Policy enables IDPS (Alert mode), TLS inspection, and URL filtering. All four diagnostic log categories are forwarded to Log Analytics.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_firewall` | Premium-tier Azure Firewall |
| `azurerm_firewall_policy` | Premium policy with IDPS (Alert) |
| `azurerm_virtual_network` | Firewall VNet |
| `azurerm_subnet` (×2) | AzureFirewallSubnet + management subnet |
| `azurerm_public_ip` (×2) | Primary + management PIPs |
| `azurerm_log_analytics_workspace` | 90-day security log retention |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd networking/firewall-premium
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Switch IDPS mode to `Deny` after validating baseline rules
- Enable TLS inspection with an intermediate CA certificate
- Add application and network rule collections to the policy

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/firewall-premium/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/firewall-policy 0.4.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/firewall-policy/0.4.0/avm/res/network/firewall-policy). Firewall threat intelligence defaults to Alert with an empty allowlist. For enabled Firewall Insights the module uses 365-day retention unless the starter specifies another value.
