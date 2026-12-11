# Architecture — Pattern #103: Azure Managed Grafana

## Design

This pattern deploys a production-ready Grafana monitoring plane on Azure. The managed service handles infrastructure, upgrades, and high availability, while the Standard SKU supports API key authentication and deterministic outbound IPs for firewall allow-listing.

## Component Diagram

```
┌─────────────────────────────────────────────────────┐
│  Azure Subscription                                  │
│                                                      │
│  ┌─────────────────────────────────────────────┐    │
│  │  Resource Group                              │    │
│  │                                              │    │
│  │  ┌──────────────────────┐                   │    │
│  │  │  Azure Managed       │◄── Grafana Admin  │    │
│  │  │  Managed Grafana     │    (deployer)     │    │
│  │  │  SystemAssigned MSI  │                   │    │
│  │  └──────────┬───────────┘                   │    │
│  │             │                               │    │
│  │  ┌──────────▼───────────┐                   │    │
│  │  │  Log Analytics       │                   │    │
│  │  │  Workspace           │                   │    │
│  │  └──────────────────────┘                   │    │
│  └─────────────────────────────────────────────┘    │
│                                                      │
│  Grafana MSI ──► Monitoring Reader (subscription)   │
└─────────────────────────────────────────────────────┘
```

## Security Model

| Concern | Control |
|---|---|
| Identity | System-assigned managed identity (no credentials) |
| Subscription access | Monitoring Reader — read-only metrics/logs |
| Admin access | Grafana Admin scoped to the Grafana resource only |
| Network | Deterministic outbound IPs enable firewall allow-listing |

## Key Design Decisions

- Native Terraform defaults to Grafana 12 and accepts Grafana 13. Bicep and AVM Terraform specify Grafana 10. See the [starter README](README.md#terraform) for upgrade checks.
- **Standard SKU**: Required for enterprise features (API keys, SMTP, team sync).
- **MSI + role assignment**: Grafana queries Azure Monitor without storing credentials.
- **Log Analytics as data source**: Can be added as a data source directly from the Grafana UI post-deploy.
