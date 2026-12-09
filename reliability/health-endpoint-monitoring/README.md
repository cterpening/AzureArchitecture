# Health Endpoint Monitoring

## Overview

This pattern deploys an Azure App Service (Linux Web App) with a dedicated health probe endpoint, continuously verified by an Application Insights standard availability web test that pings the endpoint every 5 minutes from three geographic locations. A metric alert fires immediately when availability drops below 100%, enabling rapid incident detection and response. Use this pattern whenever you need externally observable health signals for an HTTP workload running on Azure App Service.

**Source**: [Health Endpoint Monitoring pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/health-endpoint-monitoring)

**Category**: `reliability`

**Status**: Ready ✅

---

## Architecture

### Core Components

- **Azure App Service Plan (Linux)**: Hosts the web application; SKU is parameterised (`B1` default, upgrade to `S1+` for SLA).
- **Azure Linux Web App**: Application runtime with `SystemAssigned` managed identity, `https_only = true`, and a configurable health check path wired to App Service health probing.
- **Application Insights**: Collects telemetry, hosts the availability web test, and is the metric scope for the alert.
- **Application Insights Standard Web Test**: Pings `https://<hostname><health_check_path>` every 5 minutes from Miami (US), Ashburn (US), and Amsterdam (NL); validates HTTP 200 and TLS certificate validity.
- **Monitor Metric Alert**: Triggers at severity 2 when the rolling 15-minute average availability falls below 100%.
- **Log Analytics Workspace**: Centralises all diagnostic logs; Application Insights is workspace-based.
- **Monitor Diagnostic Setting**: Routes all Web App logs and metrics to the Log Analytics workspace.

### Key Design Decisions

- Web test uses `azurerm_application_insights_standard_web_test` (GA replacement for classic ping tests) for richer validation rules including TLS cert expiry checks.
- Alert window of PT15M / frequency PT5M gives one failed cycle before alerting — balances noise vs. detection speed.
- `SystemAssigned` identity is required: avoids stored credentials and allows future Key Vault secret reads.

---

## Deployed Resources

| Resource | Type | Purpose |
|----------|------|---------|
| Resource Group | `Microsoft.Resources/resourceGroups` | Logical container |
| Log Analytics Workspace | `Microsoft.OperationalInsights/workspaces` | Centralised logging |
| Application Insights | `Microsoft.Insights/components` | Application telemetry + web tests |
| App Service Plan | `Microsoft.Web/serverFarms` | Compute host (Linux) |
| Linux Web App | `Microsoft.Web/sites` | Application runtime with health probe |
| Standard Web Test | `Microsoft.Insights/webtests` | Availability monitoring from 3 locations |
| Metric Alert | `Microsoft.Insights/metricAlerts` | Availability < 100% alerting |
| Diagnostic Setting | `Microsoft.Insights/diagnosticSettings` | Logs/metrics → Log Analytics |

---

## Prerequisites

- Azure subscription with Contributor or equivalent role
- [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) >= 2.50
- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.3.0
- The deployed application must expose a health endpoint (e.g. `/health`) returning HTTP 200 when healthy

---

## Deployment

```bash
cd reliability/health-endpoint-monitoring

terraform init
terraform validate
terraform plan -var="project_name=myapp"
terraform apply -var="project_name=myapp"
```

---

## Configuration

### Key Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `project_name` | Resource naming prefix (max 12 chars) | `"healthmon"` |
| `environment` | `dev`, `staging`, or `prod` | `"dev"` |
| `location` | Azure region | `"eastus"` |
| `app_service_sku` | App Service Plan SKU | `"B1"` |
| `always_on` | Prevent cold starts (Standard+ only) | `false` |
| `health_check_path` | URL path for availability probe | `"/health"` |
| `log_retention_days` | Log Analytics retention (days) | `30` |

---

## Operational Considerations

- **Scaling**: Upgrade `app_service_sku` to `P1v3` and add `azurerm_monitor_autoscale_setting` for production workloads.
- **High Availability**: Deploy with `app_service_sku = "P1v3"` and zone balancing; for multi-region HA combine with Azure Front Door.
- **Disaster Recovery**: App Service has built-in slot-based blue/green support (Standard+ tier). Point the web test at the Front Door hostname for true end-to-end availability signal.
- **Key Metrics**: `availabilityResults/availabilityPercentage`, `requests/failed`, `exceptions/count`, `performanceCounters/requestExecutionTime`.

---

## CAF Compliance Summary

| Pillar | Score | Notes |
|--------|-------|-------|
| Security | 80% | No private endpoint; no Key Vault wiring |
| Reliability | 75% | B1 default has no SLA; no autoscale |
| Operational Excellence | 90% | Unconditional diagnostics, web test, alert |
| Performance Efficiency | 70% | No autoscale; always_on off by default |
| Cost Optimization | 85% | B1 default keeps dev costs low |

---

## References

- [Health Endpoint Monitoring pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/health-endpoint-monitoring)
- [App Service health checks](https://learn.microsoft.com/en-us/azure/app-service/monitor-instances-health-check)
- [Application Insights availability tests](https://learn.microsoft.com/en-us/azure/azure-monitor/app/availability-overview)
- [CAF Resource Abbreviations](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations)

## Runtime upgrade

Set `ARM_SUBSCRIPTION_ID` or configure an explicit subscription ID for AzureRM 4. Review the plan and test deployed code and dependencies on Node.js 24 before switching traffic.
