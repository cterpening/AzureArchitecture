# Azure Private DNS Resolver

Pattern #200 — Conditional DNS forwarding between on-premises and Azure private DNS zones.

## Overview

Azure Private DNS Resolver enables DNS query resolution between on-premises and Azure private DNS zones without deploying custom DNS VMs. This pattern deploys a resolver with inbound and outbound endpoints.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| VNet | `Microsoft.Network/virtualNetworks` | Resolver network |
| DNS Resolver | `Microsoft.Network/dnsResolvers` | Resolver |
| Inbound Endpoint | DNS component | On-prem → Azure DNS |

## References

- [Azure Private DNS Resolver overview](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview)

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)
