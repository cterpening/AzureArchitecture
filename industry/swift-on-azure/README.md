# SWIFT Connectivity on Azure

## Summary

This custom starter draws on [SWIFT Alliance Connect Virtual on Azure](https://learn.microsoft.com/en-us/industry/financial-services/architecture/swift-on-azure-vsrx-content) and provides an isolated network topology for SWIFT Alliance Connect Virtual messaging with dedicated HSM for key management, Key Vault Premium, Service Bus Premium for message queuing, and NSG-enforced network segmentation.

> ⚠️ **Dedicated HSM Prerequisites**: `azurerm_dedicated_hardware_security_module` requires Dedicated HSM quota approval. HSM provisioning is not available in sandbox subscriptions. The Terraform definition validates correctly. Bicep does not include the HSM resource (deployed via ARM separately). SWIFT also requires the Alliance Connect Virtual license.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/industry/financial-services/architecture/swift-on-azure-vsrx-content>
- **Article Title**: SWIFT Alliance Connect Virtual on Azure

## Category

`industry`

## Status

✅ implemented

## Architecture Overview

- **Isolated VNet** (10.20.0.0/16) — SWIFT messaging subnet + HSM subnet
- **NSG** — deny-all inbound with explicit SWIFT GPI allow on 443
- **Dedicated HSM** (payShield10K) — SWIFT-compliant key management hardware
- **Key Vault Premium** — wraps HSM-backed keys for message signing
- **Service Bus Premium** — inbound/outbound SWIFT message queues with duplicate detection and dead-letter
- **DataClassification: Confidential** — all resource tags mark data as confidential per SWIFT policy

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| SWIFT VNet | `vnet-swift-<project>-<suffix>` | 10.20.0.0/16 |
| NSG | `nsg-swift-<project>-<suffix>` | Deny-all default |
| Dedicated HSM | `hsm-<project>-<suffix>` | payShield10K |
| Key Vault | `kv-<project>-<suffix>` | Premium SKU |
| Service Bus | `sb-<project>-<env>-<suffix>` | Premium, 1 MU |
| Log Analytics | `log-<project>-<env>-<suffix>` | 90-day retention |

## Prerequisites

- Dedicated HSM quota approval
- SWIFT Alliance Connect Virtual license
- `Microsoft.HardwareSecurityModules` provider registered

## Cost Considerations

- Dedicated HSM (payShield10K): ~$5,000/month
- Service Bus Premium: ~$677/month (1 MU)
- Key Vault Premium: ~$1/10,000 operations

## Known Gaps

- Alliance Connect Virtual VM not included — requires SWIFT-certified image
- ExpressRoute/VPN for on-premises SWIFT integration not included
- SWIFT Inspector and Alliance Messaging Hub not configured
