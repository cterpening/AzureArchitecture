# Azure Elastic SAN

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

Pattern #238 — Deploy an Azure Elastic SAN with a Premium_LRS SKU, a volume group with platform-managed encryption, and a 256 GiB iSCSI volume.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_elastic_san` | Elastic SAN appliance (Premium_LRS, 1 TiB base) |
| `azurerm_elastic_san_volume_group` | Volume group (iSCSI, platform encryption) |
| `azurerm_elastic_san_volume` | 256 GiB block volume |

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
| Workload | elastic-san |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- Elastic SAN is available in select regions (East US, West US 2, West Europe)
- `base_size_in_tib` minimum is 1 TiB; additional capacity via `extended_size_in_tib`
- iSCSI protocol connects volumes to VMs, AKS, or VMware workloads
- `Premium_LRS` provides sub-millisecond latency with local redundancy

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py storage/azure-elastic-san/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/elastic-san/elastic-san/volume-group/volume 0.1.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/elastic-san/elastic-san/volume-group/volume/0.1.1/avm/res/elastic-san/elastic-san/volume-group/volume).

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.ElasticSan/elasticSans.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $2.69 | $81.92 | $983.04 |
| Including example usage | $3.15 | $95.72 | $1,148.64 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
