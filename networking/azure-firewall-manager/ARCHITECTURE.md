# Architecture — Azure Firewall Manager

## Overview

Azure Firewall Manager provides centralized security policy and route management for cloud-based security perimeters. This pattern deploys a Premium firewall policy with threat intelligence and Log Analytics insights.

## Architecture Diagram

```
┌─────────────────────────────────────────────┐
│           Azure Firewall Manager            │
│                                             │
│  ┌──────────────────────────────────────┐   │
│  │      Firewall Policy (Premium)       │   │
│  │  - Threat Intel: Alert               │   │
│  │  - IDPS, TLS Inspection              │   │
│  └──────────────┬───────────────────────┘   │
│                 │                           │
│  ┌──────────────▼───────────────────────┐   │
│  │     Log Analytics Workspace          │   │
│  └──────────────────────────────────────┘   │
└─────────────────────────────────────────────┘
```

## Security Controls

- Premium SKU enables IDPS and TLS inspection
- Threat intelligence feed in Alert mode
- All logs shipped to Log Analytics
