# Architecture — Azure Functions Flex Consumption Plan

## Pattern #152

## Overview

For the optional [carbon measurement workload](examples/carbon-intensity/README.md), an exporter submits a reporting window to an HTTP function. The function writes the raw measurement to ADLS Gen2, computes grams CO₂e per completed unit and stores a second record for reporting. The function identity has data access on the two dedicated containers.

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

## Optional carbon scoring workflow

```mermaid
flowchart LR
    Exporter["Meter or reporting system"] -->|Energy, grid intensity and completed units| Worker[".NET 11 scoring function"]
    Worker -->|Create or verify original measurement| Raw["ADLS Gen2 raw container"]
    Worker -->|Write score for the same measurement ID| Scores["ADLS Gen2 scores container"]
    Scores -->|Read access granted by operator| Report["Reporting consumer"]
```

The worker returns success after both records exist. Retrying the same measurement completes an interrupted score write. The caller supplies energy readings, embodied emissions and the reporting boundary. [Measurement contract and local checks](examples/carbon-intensity/README.md)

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
