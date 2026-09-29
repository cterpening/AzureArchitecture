# Azure Virtual Network Manager

Pattern #199 — Centralized VNet governance and connectivity with Azure Virtual Network Manager.

## Overview

Azure Virtual Network Manager provides centralized management of virtual networks with network groups, connectivity configurations, and security admin rules. This pattern deploys a Network Manager scoped to a subscription.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Network Manager | `Microsoft.Network/networkManagers` | VNet governance hub |

## References

- [Azure Virtual Network Manager overview](https://learn.microsoft.com/en-us/azure/virtual-network-manager/overview)
