# SWIFT Connectivity on Azure

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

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

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $22.26 | $677.08 | $8,124.90 |
| Including example usage | $22.71 | $690.91 | $8,290.86 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Dedicated HSM (payShield10K): ~$5,000/month
- Service Bus Premium: ~$677/month (1 MU)
- Key Vault Premium: ~$1/10,000 operations

## Known Gaps

- Alliance Connect Virtual VM not included — requires SWIFT-certified image
- ExpressRoute/VPN for on-premises SWIFT integration not included
- SWIFT Inspector and Alliance Messaging Hub not configured

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-servicebus-namespace 0.5.0](https://registry.terraform.io/modules/Azure/avm-res-servicebus-namespace/azurerm/0.5.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py industry/swift-on-azure/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/service-bus/namespace 0.17.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/service-bus/namespace/0.17.2/avm/res/service-bus/namespace). The namespace module selects TLS 1.2 and requests zone redundancy in supported regions. An explicit access or zone setting in the starter takes precedence.
