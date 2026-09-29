# Architecture — Azure OpenAI Batch API

## Pattern #143

## Overview
Azure OpenAI Batch API enables cost-efficient, asynchronous processing of large inference workloads. Files are uploaded to Blob Storage, a batch job is submitted via REST API, and outputs are written back to a blob container.

## Component Diagram
```
┌───────────────────────────────────────────────────┐
│  Resource Group                                   │
│                                                   │
│  ┌──────────────────────┐                         │
│  │  Azure OpenAI (S0)   │                         │
│  │  System Identity     │                         │
│  └──────────┬───────────┘                         │
│             │ read/write                          │
│  ┌──────────▼───────────┐                         │
│  │  Storage Account     │                         │
│  │  ├─ batch-input      │ ← JSONL upload          │
│  │  └─ batch-output     │ → result files          │
│  └──────────────────────┘                         │
│                                                   │
│  ┌──────────────────────┐                         │
│  │  Log Analytics WS    │                         │
│  └──────────────────────┘                         │
└───────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Batch API** is 50 % cheaper than online inference for non-latency-sensitive workloads
- **Managed identity** avoids key-based auth between OpenAI and Storage
- **Separate containers** for input/output enable lifecycle management policies

## Security Controls
- Public network access can be disabled post-deployment for production
- No SAS keys exposed; managed identity used for storage access
- All diagnostic logs captured in Log Analytics

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
