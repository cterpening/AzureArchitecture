# Azure Load Balancer Internal

Pattern #178 — Internal (private) Standard Load Balancer for backend tier traffic distribution.

## Overview

Azure Internal Load Balancer distributes traffic within a virtual network without exposing a public IP. This pattern deploys a Standard ILB with backend pool, health probe, and load balancing rule.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| VNet | `Microsoft.Network/virtualNetworks` | Network |
| Internal LB | `Microsoft.Network/loadBalancers` | Traffic distribution |
| Backend Pool | LB component | Target VMs/VMSS |
| Health Probe | LB component | TCP port 80 |
| LB Rule | LB component | Port 80 forwarding |

## References

- [Azure Load Balancer overview](https://learn.microsoft.com/en-us/azure/load-balancer/load-balancer-overview)
- [Internal Load Balancer](https://learn.microsoft.com/en-us/azure/load-balancer/load-balancer-internal-overview)
