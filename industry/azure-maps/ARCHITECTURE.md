# Architecture: Azure Maps

## Design Decisions

### G2 SKU
The starter provisions the Gen2 G2 SKU. Microsoft retired Gen1 S0 and S1 on September 15, 2026. [Azure Maps pricing tier guidance](https://learn.microsoft.com/en-us/azure/azure-maps/how-to-manage-pricing-tier)

### RBAC over Subscription Keys
The system-assigned identity is granted `Azure Maps Data Reader` role to enable server-side API calls without subscription keys in application code.

## Usage Pattern

```
Web/Mobile App
   │  Client-side: Azure Maps Web SDK (subscription key or SAS token)
   │
   ▼
Azure Maps (maps-maps-dev)
   ├─ Render API → map tiles
   ├─ Search API → geocoding
   └─ Route API → routing

Backend Service
   │  Server-side: REST API with Bearer token
   │  identity → Azure Maps Data Reader RBAC
   ▼
Azure Maps REST API
```

## Security Architecture

| Control | Implementation |
|---|---|
| Server auth | Managed identity + Azure Maps Data Reader RBAC |
| Client auth | SAS token (short-lived, server-issued) or subscription key |
| CAF tagging | All 6 mandatory tags applied |
