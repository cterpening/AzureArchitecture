# Architecture — Azure Firewall Premium

## Pattern #160

## Overview
Azure Firewall Premium adds enterprise-grade capabilities on top of Standard: IDPS with thousands of signatures, TLS inspection for encrypted traffic, URL filtering with category-based controls, and Web categories.

## Component Diagram
```
┌──────────────────────────────────────────────────────────┐
│  Resource Group                                          │
│                                                          │
│  [ VNet 10.0.0.0/16 ]                                    │
│      ├─ AzureFirewallSubnet /26      ← data plane        │
│      └─ AzureFirewallManagementSubnet /26 ← mgmt plane   │
│                                                          │
│  [ Azure Firewall Premium ]                              │
│      - Premium Firewall Policy                           │
│      - IDPS: Alert mode                                  │
│      - TLS Inspection (optional CA cert)                 │
│      - URL Filtering                                     │
│                                                          │
│  [ Log Analytics (90d) ]                                 │
│      ← Application/Network/ThreatIntel/IDS logs          │
└──────────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Premium SKU** required for IDPS, TLS inspection, and URL categories
- **Management subnet** for forced-tunnel scenarios (when 0.0.0.0/0 UDR is in place)
- **IDPS Alert mode** initially — switch to Deny after tuning signatures

## Security Controls
- IDPS protects against lateral movement and known exploits
- 90-day log retention supports forensic investigation
- All diagnostic categories captured

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
