# Architecture: Azure Managed Grafana + Prometheus

## Design Decisions

### Fully Managed Observability Stack
Both Grafana and Prometheus are fully managed by Azure:
- No Grafana server to patch or scale
- No Prometheus server to size or maintain
- High availability and SLA provided by Azure

### System-Assigned Identity for Data Source Access
Grafana uses its system-assigned managed identity with the `Monitoring Reader` role to query Azure Monitor, Azure Resource Graph, and Log Analytics without API keys or service principals.

### Grafana version
Native Terraform pins Grafana 12. The Bicep and AVM Terraform configurations specify Grafana 10. The [starter README](README.md#terraform) describes the dashboard and Prometheus checks for a workspace upgrade.

### Azure Monitor Workspace vs Prometheus Server
Azure Monitor managed Prometheus (`Microsoft.Monitor/accounts`) is a PromQL-compatible metrics store backed by Azure infrastructure. It replaces the need for a self-hosted Prometheus server for Azure workloads.

## Architecture Diagram

```
Metrics Sources                   Grafana
──────────────────────────────────────────────────────
AKS Pods                         ┌──────────────────────┐
  │ (via AKS managed Prometheus) │ Azure Managed Grafana │
  │                               │ amg-grafana-dev       │
  ▼                               │                       │
Azure Monitor Workspace ─────────►│ Data Sources:         │
  amp-grafana-dev                  │  ├─ Prometheus (AMW) │
  (PromQL endpoint)                │  ├─ Log Analytics     │
                                   │  └─ Azure Monitor     │
Azure Resources                   │                       │
  │ (metrics via ARM)  ──────────►│ Dashboards:           │
  │                               │  ├─ Kubernetes        │
Log Analytics                     │  ├─ Node metrics       │
  log-grafana-dev     ──────────►│  └─ Custom            │
  (KQL queries)                   └──────────────────────┘
```

## Prometheus Scraping Pipeline (AKS)

```
AKS Pod (exposes /metrics on port 9090)
   │
   ▼
Azure Monitor Metrics Agent (DaemonSet in kube-system)
   │ configured via azuremonitormetrics CRD
   │
   ▼
Azure Monitor Workspace (amp-grafana-dev)
   │ storage: 18 months default
   │
   ▼
Grafana PromQL Query → Dashboard Panel
```

## RBAC Model

| Principal | Role | Scope | Purpose |
|---|---|---|---|
| Grafana System Identity | Monitoring Reader | Resource Group | Read Azure metrics |
| Admin users | Grafana Admin | Grafana instance | Manage dashboards/users |
| Viewer users | Grafana Viewer | Grafana instance | Read-only dashboard access |

## Security Architecture

| Control | Implementation |
|---|---|
| Authentication | Azure AD SSO (no local users) |
| Authorization | Grafana RBAC (Admin/Editor/Viewer) |
| Metrics access | System-assigned identity (Monitoring Reader) |
| API keys | Disabled (`api_key_enabled = false`) |
| Network | Public (restrict with Private Link in production) |
| CAF tagging | All 6 mandatory tags applied |

## Data Retention

| Store | Default Retention | Configure |
|---|---|---|
| Azure Monitor Workspace | 18 months | Not configurable |
| Log Analytics | 30 days | `retention_in_days` variable |
| Grafana dashboards | Persisted | Managed by Azure |
