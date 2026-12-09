# Health Endpoint Monitoring — Architecture Notes

**Source**: [Health Endpoint Monitoring pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/health-endpoint-monitoring)

---

## Architecture Overview

```
[Application Insights Web Test]
  │  (HTTP GET every 5 min, 3 locations)
  ▼
[Linux Web App] ─── /health endpoint ──► HTTP 200
  │  SystemAssigned identity
  │  https_only = true
  │  APPLICATIONINSIGHTS_CONNECTION_STRING (app setting)
  │
  ├── [App Service Plan (Linux, B1/S1/P1v3)]
  │
  └── [Application Insights]
        │  workspace-based
        ├── [Standard Web Test] ── availability metric
        │
        └── [Metric Alert]  (avg availability < 100% / 15 min window)

[Web App Diagnostic Setting] ──► [Log Analytics Workspace]
```

---

## Component Details

### App Service Plan
- **Azure Service**: `Microsoft.Web/serverFarms`
- **SKU / Tier**: `B1` default; upgrade to `S1` or `P1v3` for SLA and autoscale
- **Purpose**: Provides the compute host for the Linux Web App
- **Key Settings**: `os_type = "Linux"`; SKU parameterised via `var.app_service_sku`
- **Managed Identity**: N/A (identity is on the Web App)
- **Diagnostics**: Not directly supported; covered via Web App diagnostic setting

### Linux Web App
- **Azure Service**: `Microsoft.Web/sites`
- **SKU / Tier**: Inherits from App Service Plan
- **Purpose**: Application runtime; exposes the `/health` endpoint that is externally probed
- **Key Settings**: `https_only = true`; `health_check_path` configurable; `node_version = "24-lts"`
- **Managed Identity**: `SystemAssigned` — enables passwordless access to Azure resources
- **Diagnostics**: `azurerm_monitor_diagnostic_setting` → `category_group = "allLogs"` + `AllMetrics`

### Application Insights
- **Azure Service**: `Microsoft.Insights/components`
- **SKU / Tier**: Workspace-based (linked to Log Analytics workspace)
- **Purpose**: Application telemetry collection; hosts standard web tests; metric alert scope
- **Key Settings**: `application_type = "web"`; connection string injected into Web App app settings
- **Managed Identity**: N/A
- **Diagnostics**: Workspace-based — telemetry flows directly to Log Analytics

### Application Insights Standard Web Test
- **Azure Service**: `Microsoft.Insights/webtests`
- **Purpose**: Pings `https://<hostname>/health` every 5 minutes from 3 Azure edge locations
- **Key Settings**:
  - `frequency = 300` (5 minutes)
  - `timeout = 30` seconds
  - `geo_locations`: Miami (US), Ashburn (US), Amsterdam (NL)
  - Validates HTTP 200 and TLS cert validity (7-day remaining lifetime threshold)
- **Managed Identity**: N/A
- **Diagnostics**: Results surface as `availabilityResults` metrics in Application Insights

### Monitor Metric Alert
- **Azure Service**: `Microsoft.Insights/metricAlerts`
- **Purpose**: Triggers when rolling 15-minute average availability drops below 100%
- **Key Settings**:
  - `severity = 2` (Warning)
  - `frequency = "PT5M"`, `window_size = "PT15M"`
  - Metric: `availabilityResults/availabilityPercentage < 100` (Average)
  - Scoped to Application Insights resource
- **Managed Identity**: N/A

### Log Analytics Workspace
- **Azure Service**: `Microsoft.OperationalInsights/workspaces`
- **SKU / Tier**: `PerGB2018` (pay-per-use)
- **Purpose**: Central log sink for Web App diagnostics; backing store for workspace-based Application Insights
- **Key Settings**: Retention parameterised via `var.log_retention_days` (30–730 days)
- **Managed Identity**: N/A
- **Diagnostics**: Self-contained; no additional diagnostic setting needed

---

## Data Flow

1. A deployed application serves HTTP traffic and exposes a `/health` endpoint returning `200 OK`.
2. Application Insights Standard Web Test fires every 5 minutes from 3 geographic locations, issuing an HTTP GET to `https://<app-hostname>/health`.
3. Results are recorded as `availabilityResults` metrics in Application Insights (and persisted in the backing Log Analytics workspace).
4. The Monitor Metric Alert evaluates the 15-minute average availability every 5 minutes; if < 100%, an alert fires (severity 2).
5. Application telemetry (requests, exceptions, dependencies, traces) flows from the running app via the `APPLICATIONINSIGHTS_CONNECTION_STRING` app setting to Application Insights.
6. Web App platform logs (HTTP logs, console logs, app event logs) are routed via the diagnostic setting to Log Analytics.

---

## Networking

- All resources are deployed in the public network configuration (no VNet integration by default).
- `https_only = true` is enforced on the Web App — HTTP requests are redirected to HTTPS.
- **Production hardening**: Add `azurerm_app_service_virtual_network_swift_connection` for VNet integration and `azurerm_private_endpoint` for Log Analytics and Application Insights to remove public exposure.

---

## Identity & Access

| Principal | Role | Scope | Why |
|-----------|------|-------|-----|
| Web App (SystemAssigned) | *(none assigned by this template)* | — | Identity created; assign roles as needed (e.g. Key Vault Secrets User) |

---

## Scaling & Performance

- Default `B1` SKU supports manual scaling only; no SLA.
- Upgrade to `S1` or `P1v3` and add `azurerm_monitor_autoscale_setting` (CPU ≥ 70% → scale out) for production.
- `always_on` defaults to `false` to stay compatible with B1; set `true` on Standard+ to eliminate cold starts.

---

## Reliability

- Availability web test covers 3 independent geographic locations — a single region outage does not suppress the alert.
- PT15M window requires sustained degradation before alert, reducing false positives from transient network blips.
- **Gap**: Default `B1` SKU has no Microsoft SLA. Upgrade to `S1+` for 99.95% uptime SLA.

---

## Deviations from Reference Architecture

| Deviation | Reason |
|-----------|--------|
| No VNet integration | Keeps the pattern self-contained; add as post-deploy hardening |
| No autoscale rule | Out of scope for the health-endpoint pattern; add separately |
| No action group on the metric alert | Keeps the pattern minimal; wire an existing action group via `action` block |

---

## Open Questions / Future Work

- [ ] Add `azurerm_monitor_action_group` and wire it to the metric alert
- [ ] Add `azurerm_monitor_autoscale_setting` for Standard+ plans
- [ ] Enable VNet integration + private endpoints for production
- [ ] Add Key Vault reference for any application secrets
