# Architecture: Azure Maps

## Design Decisions

### G2 SKU
G2 is the current generation SKU supporting Azure AD RBAC authentication and Azure Maps Creator (indoor mapping). S0 is legacy and only supports subscription key auth. Use G2 for all new deployments.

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
