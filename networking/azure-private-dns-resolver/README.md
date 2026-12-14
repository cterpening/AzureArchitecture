# Azure Private DNS Resolver

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #200 — Conditional DNS forwarding between on-premises and Azure private DNS zones.

## Overview

Azure Private DNS Resolver enables DNS query resolution between on-premises and Azure private DNS zones without deploying custom DNS VMs. This pattern deploys a resolver with inbound and outbound endpoints.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| VNet | `Microsoft.Network/virtualNetworks` | Resolver network |
| DNS Resolver | `Microsoft.Network/dnsResolvers` | Resolver |
| Inbound Endpoint | DNS component | On-prem → Azure DNS |

## References

- [Azure Private DNS Resolver overview](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview)

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-dnsresolver 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-network-dnsresolver/azurerm/0.9.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/azure-private-dns-resolver/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/dns-resolver 0.5.8](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/dns-resolver/0.5.8/avm/res/network/dns-resolver).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.92 | $180.00 | $2,160.00 |
| Including example usage | $6.37 | $193.80 | $2,325.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
