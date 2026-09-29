# Azure Managed Disks ZRS

Pattern #255 — Deploy zone-redundant managed disks (Premium_ZRS) for OS and data volumes that survive availability zone failures.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_managed_disk` (OS) | 128 GiB Premium_ZRS OS disk |
| `azurerm_managed_disk` (data) | 512 GiB Premium_ZRS data disk |

## Notes
- `Premium_ZRS` replicates synchronously across 3 AZs — survives single zone failure
- ZRS disks are not zone-pinned (no `zone` attribute set)
- Supported regions: East US, West Europe, West US 2, North Europe
