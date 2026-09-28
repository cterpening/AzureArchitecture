# Architecture — Azure API Center

## Design Decisions

- **API Center + APIM paired** — Center is the catalog/inventory, APIM is the runtime gateway
- **ARM template for API Center** — `azurerm_api_center` not available in TF provider 3.x; use AzureRM 4.x or azapi provider for native support
- **Developer SKU** for non-production — replace with BasicV2 or StandardV2 for production
- **System MSI** on both resources — for least-privilege integration

## API Governance Architecture

```
API Producers (teams)
       │ register APIs
       ▼
Azure API Center (catalog)
  ├─ API Inventory (all APIs, any platform)
  ├─ Versions & Deployments
  ├─ Environments (dev/staging/prod)
  └─ Compliance metadata
       │ sync
       ▼
Azure API Management (gateway)
  ├─ Policy enforcement
  ├─ Rate limiting / quotas
  ├─ OAuth2 / subscription keys
  └─ Developer portal
       │
       ▼
API Consumers
```

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
