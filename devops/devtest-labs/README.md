# Azure DevTest Labs

Pattern #254 — Deploy Azure DevTest Labs with cost control policies: max 5 VMs per user and allowed VM sizes.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_dev_test_lab` | DevTest Lab |
| `azurerm_dev_test_policy` × 2 | Max VM count and allowed VM sizes |

## Notes
- DevTest Labs enables cost-controlled dev/test environments
- Additional policies: auto-shutdown, IP restriction, marketplace images
