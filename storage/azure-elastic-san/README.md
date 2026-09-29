# Azure Elastic SAN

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
terraform init -backend=false
terraform validate
terraform plan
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
