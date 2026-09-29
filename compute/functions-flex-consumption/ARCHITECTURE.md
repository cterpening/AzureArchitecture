# Architecture — Azure Functions Flex Consumption Plan

## Pattern #152

## Overview
Flex Consumption combines the serverless billing model (pay per execution) with fast startup, controlled concurrency, and first-class VNet integration — filling the gap between Consumption and Premium plans.

## Component Diagram
```
┌────────────────────────────────────────────────────┐
│  Resource Group                                    │
│                                                    │
│  [ Flex Consumption Plan (FC1, Linux) ]            │
│          │                                         │
│          └─ [ Function App ]                       │
│                  │                                 │
│                  ├─ Telemetry → App Insights        │
│                  ├─ Storage  → Storage Account     │
│                  └─ Identity → System Assigned     │
│                                                    │
│  [ Log Analytics Workspace ] ← App Insights        │
└────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **FC1 SKU** is the Flex Consumption plan SKU — not available in all regions
- **System identity** enables downstream RBAC without connection strings
- **Workspace-based Application Insights** centralises telemetry with Log Analytics

## Security Controls
- HTTPS-only enforced
- Managed identity for downstream access
- Storage TLS 1.2, public blob access disabled

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
