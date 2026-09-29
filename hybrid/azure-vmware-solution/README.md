# Azure VMware Solution (AVS)

Pattern #233 — Deploy an Azure VMware Solution private cloud with 3-node AV36 management cluster, a /22 management network block, and CAF-compliant tagging.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_vmware_private_cloud` | AVS private cloud (AV36, 3-node cluster) |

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
| Workload | avs |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- AVS requires quota approval in the target region before deployment
- Provisioning takes ~4 hours in production
- The `/22` network block must not overlap with on-premises or Azure VNet ranges
- `internet_connection_enabled = false` enforces private-only egress by default
- SKU `av36` = 36-core Intel-based bare-metal hosts
