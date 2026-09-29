# Architecture — Azure API Management Internal VNet

## Overview

APIM in Internal VNet mode places the gateway exclusively inside a private subnet. All API traffic flows through VNet only — accessible via private IP, ExpressRoute, or VPN. This is the recommended topology for enterprise integration hubs where APIs must never be publicly reachable.

## Architecture Diagram

```
Internet → (blocked)

Private Clients / Apps (VNet-peered)
          │
          ▼
  ┌───────────────────────────────────┐
  │  VNet: 10.0.0.0/16               │
  │  snet-apim: 10.0.1.0/24          │
  │  ┌────────────────────────────┐  │
  │  │  APIM (Internal mode)      │  │
  │  │  Private IP only           │  │
  │  │  MSI: SystemAssigned       │  │
  │  └────────────────────────────┘  │
  └───────────────────────────────────┘
```

## References
- [APIM internal VNet](https://learn.microsoft.com/en-us/azure/api-management/api-management-using-with-internal-vnet)
