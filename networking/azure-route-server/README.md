# Azure Route Server

Pattern #198 — Dynamic routing between NVAs and Azure VNets using Azure Route Server.

## Overview

Azure Route Server simplifies dynamic routing between network virtual appliances (NVAs) and Azure virtual networks using BGP. This pattern deploys Route Server in a dedicated subnet.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| VNet | `Microsoft.Network/virtualNetworks` | Network |
| RouteServerSubnet | Subnet | Required dedicated subnet |
| Public IP | `Microsoft.Network/publicIPAddresses` | Route Server endpoint |
| Route Server | `Microsoft.Network/routeServers` | BGP routing hub |

## References

- [Azure Route Server overview](https://learn.microsoft.com/en-us/azure/route-server/overview)

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)
