# Architecture — Azure App Service Autoscale

## Pattern #151

## Overview
Azure Monitor Autoscale evaluates CPU (and optionally memory/queue) metrics on the App Service plan and automatically adjusts the number of running instances. Cooldown periods prevent oscillation.

## Component Diagram
```
┌─────────────────────────────────────────────────────┐
│  Resource Group                                     │
│                                                     │
│  [ App Service Plan (PremiumV3, Linux) ]            │
│          │                                          │
│          ├─ Hosts: App Service (Node 18 LTS)        │
│          │                                          │
│          └─ [ Monitor Autoscale Setting ]           │
│                  │                                  │
│                  ├─ CPU > 70% → +1 instance         │
│                  │   (cooldown 5m)                  │
│                  │                                  │
│                  └─ CPU < 30% → -1 instance         │
│                      (cooldown 10m)                 │
│                                                     │
│  [ Log Analytics Workspace ]                        │
└─────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **PremiumV3** required for autoscale with VNet integration capability
- **CPU-based scaling** is the most common and simplest first autoscale rule
- **Asymmetric cooldowns** (5m scale-out, 10m scale-in) prevent rapid oscillation

## Security Controls
- System-assigned identity for passwordless downstream service access
- HTTPS-only enforced; HTTP is redirected

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
