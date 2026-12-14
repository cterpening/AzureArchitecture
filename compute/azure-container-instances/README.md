# Azure Container Instances

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

Pattern #190 — Serverless containers on demand with Azure Container Instances.

## Overview

Azure Container Instances provides the fastest and simplest way to run containers in Azure without managing VMs. This pattern deploys a single container group with a public IP and system-assigned managed identity.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Container Group | `Microsoft.ContainerInstance/containerGroups` | Container runtime |

## References

- [Azure Container Instances overview](https://learn.microsoft.com/en-us/azure/container-instances/container-instances-overview)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-containerinstance-containergroup 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-containerinstance-containergroup/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## AVM compatibility

**Bicep.** All 13 MCR-published avm/res/container-instance/container-group releases from 0.1.0 through 0.7.1 require integer CPU requests. The original uses 0.5 CPU or a configurable decimal CPU allocation. A fractional request fails the registry interface before deployment.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $1.59 | $48.24 | $578.85 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
