# Azure Orbital Ground Station

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

The original Terraform starter uses AzureRM 4.81.0. This release supports both the native `azurerm_orbital_spacecraft` resource and the `enabled_metric` diagnostic block. AzureRM 5 removed the spacecraft resource.

Historical example. Azure Orbital Ground Station retired in 2024. The spacecraft resources below describe an existing design. Azure no longer offers this deployment path. [Microsoft retirement notice](https://azure.microsoft.com/en-us/updates?id=Azure-Orbital-Ground-Station-Retirement)

## Summary
Azure Orbital enabled communication with low-Earth-orbit (LEO) satellites using Microsoft's global ground station network. This historical template declared spacecraft registration with TLE data and an S-band downlink.

## Source
[Azure Orbital overview](https://learn.microsoft.com/en-us/azure/orbital/overview)

## Category
industry

## Status
Historical reference for the retired service.

## Architecture Overview
The historical design registered a spacecraft with its NORAD ID and two-line element (TLE) set. The example specified an S-band downlink. Contact profiles and scheduled contacts were separate steps after approval.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_orbital_spacecraft` | Spacecraft registration (ISS, TLE, S-band link) |
| `azurerm_log_analytics_workspace` | Platform logging |

## Inspecting the historical configuration

The [Terraform source](terraform/orbital.tf) and [Bicep source](bicep/main.bicep) preserve the original resource definitions. Use backend-disabled Terraform validation or local Bicep compilation for archival review.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.Orbital/spacecrafts.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Orbital/spacecrafts.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
