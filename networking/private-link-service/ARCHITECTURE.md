# Architecture — Azure Private Link Service

## Pattern #161

## Overview
Private Link Service is the provider side of Private Link. It wraps an internal load balancer so consumers in other VNets/subscriptions/tenants can connect via a Private Endpoint without exposing traffic to the internet.

## Component Diagram
```
  Provider VNet                       Consumer VNet
  ─────────────────                   ──────────────────
  [ Backend VMs ] ──► [ ILB ] ──►  [ Private Link Service ]
                                          │
                                          │ alias
                                          ▼
                                    [ Private Endpoint ]
                                          │
                                    Consumer App
```

## Key Design Decisions
- **Standard ILB required** — Basic LB is not supported with Private Link Service
- **Network policies disabled** on provider subnet for PLS NAT to work
- **Service alias** is the publishable connection string for consumers

## Security Controls
- Visibility subscription list restricts who can discover the alias
- Auto-approval list controls who gets instant access vs. requiring manual approval
- Traffic never traverses the public internet

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
