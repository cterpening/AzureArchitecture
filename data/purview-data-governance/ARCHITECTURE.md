# Architecture — Microsoft Purview Data Governance

## Design Decisions

- **Purview System MSI** used for scanning to avoid managing service principal credentials
- **Event Hub Standard** provides Kafka endpoint for real-time Purview event streaming
- **Managed Resource Group** created by Purview automatically — do not manage those resources directly

## Data Flow

```
Data Sources (Storage / SQL / ADX)
         │
         ▼ scan
Microsoft Purview Account
  ├─ Data Map (catalog, classifications, lineage)
  ├─ Insights (data estate overview)
  └─ Notifications → Event Hub → downstream consumers
```

## Security Architecture

- Purview MSI scans source data with `Storage Blob Data Reader` role
- All endpoints (catalog, scan) are HTTPS/TLS 1.2+
- Private endpoint deployment recommended for production

## Reliability

- Purview is a managed PaaS service with built-in HA
- Event Hub Standard with 1 partition per topic for notification fanout

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
