# Availability Zones Pattern

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The cache resource in this starter uses classic Azure Cache for Redis. New customers lost access to Basic, Standard and Premium creation on April 1, 2026. Eligible existing customers can continue during the retirement period through September 30, 2028. For new workloads, evaluate Azure Managed Redis and verify client, cluster, authentication and region compatibility. [Microsoft Redis lifecycle update](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

Pattern #243 — Deploy zone-redundant resources across Availability Zones 1, 2, and 3: Standard Load Balancer with zone-redundant public IP, zone-balanced VMSS, and Premium Redis Cache.

The [Bicep template](bicep/main.bicep) requires the secure parameter `adminPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_virtual_network` | VNet spanning all zones |
| `azurerm_subnet` × 2 | App and LB subnets |
| `azurerm_public_ip` | Standard SKU, zones [1,2,3] |
| `azurerm_lb` | Standard LB, zone-redundant frontend |
| `azurerm_linux_virtual_machine_scale_set` | VMSS across zones 1,2,3 with `zone_balance = true` |
| `azurerm_redis_cache` | Premium Redis, zones [1,2] |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | az-pattern |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- Region must support Availability Zones (East US, West Europe, etc.)
- Standard SKU LB and PIPs are required — Basic SKU does not support zones
- VMSS `zone_balance = true` distributes VMs evenly across zones 1, 2, 3
- Redis Premium tier required for zone pinning

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## OS image and migration

The zonal scale set uses Canonical Ubuntu 24.04 LTS Gen2. Plan the image rollout and validate boot, health and application startup on an isolated instance before replacing existing instances. [Canonical image identifiers](https://documentation.ubuntu.com/azure/azure-how-to/instances/find-ubuntu-images/)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-network-loadbalancer 0.6.1](https://registry.terraform.io/modules/Azure/avm-res-network-loadbalancer/azurerm/0.6.1). SAP HA frontend addresses are read from Azure after the load balancers are created. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py reliability/availability-zones/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/load-balancer 0.8.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/load-balancer/0.8.0/avm/res/network/load-balancer). The load balancer module preserves the original frontend placement and backend pool identifiers. Probes and load-balancing rules explicitly request the standard service defaults where the original omitted them.

## AVM compatibility

**Bicep.** The load balancer AVM retains the zonal public IP. The scale set stays native to preserve zoneBalance=true.

## Private VM workload

[The two-tier VM workload](vm-workload/README.md) adds private HTTPS ingress, zone-spanning front-end and API scale sets, a per-instance data disk and an optional shared platform hub.

## SharePoint Server farm

The [SharePoint Server companion](sharepoint/README.md) places four private Windows hosts across zones and checks document continuity through a planned SQL availability-group failover.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $20.35 | $619.04 | $7,428.48 |
| Including example usage | $20.81 | $632.84 | $7,594.08 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
