# Azure Application Gateway v2

Pattern #179 — WAF-enabled Application Gateway v2 for secure web application delivery.

## Overview

Azure Application Gateway v2 provides layer-7 load balancing with integrated WAF (OWASP 3.2) and autoscaling. This pattern deploys a WAF_v2 gateway with public IP, backend pool, and prevention-mode WAF.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| VNet | `Microsoft.Network/virtualNetworks` | Gateway network |
| Public IP | `Microsoft.Network/publicIPAddresses` | Public endpoint |
| App Gateway | `Microsoft.Network/applicationGateways` | WAF + L7 LB |

## References

- [Application Gateway overview](https://learn.microsoft.com/en-us/azure/application-gateway/overview)
- [WAF policy](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/ag-overview)
