# Architecture — Azure Defender for IoT

## Pattern #158

## Overview
Microsoft Defender for IoT provides agent-based and agentless security for IoT/OT environments. The IoT Security Solution resource attaches to IoT Hubs and analyses device behaviour, messages, and configuration for threats.

## Component Diagram
```
┌───────────────────────────────────────────────────────┐
│  Resource Group                                       │
│                                                       │
│  [ IoT Hub S1 ]                                       │
│        │                                              │
│        └─ [ Defender for IoT Security Solution ]      │
│                  │                                    │
│                  ├─ 15 built-in recommendations       │
│                  ├─ Anomaly detection                 │
│                  ├─ Raw events export                 │
│                  │                                    │
│                  └─ [ Log Analytics (90d) ]           │
└───────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **All recommendations enabled** for maximum coverage in dev/test
- **90-day retention** supports compliance investigations
- **Raw events export** enables custom KQL queries in Log Analytics

## Security Controls
- Defender monitors device twins, messages, and module settings
- Alerts surface in Microsoft Defender for Cloud dashboard
- Integration with Sentinel for unified SIEM/SOAR

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
