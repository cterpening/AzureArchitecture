# Azure Managed Grafana + Prometheus

## Summary

Azure Managed Grafana (Standard SKU, Grafana 10) integrated with Azure Monitor managed Prometheus workspace for cloud-native observability. Grafana provides rich dashboarding and alerting, Prometheus provides metrics collection and querying via PromQL, and Log Analytics provides log correlation — all managed by Azure with no infrastructure to operate.

## Source

[Azure Managed Grafana overview](https://learn.microsoft.com/en-us/azure/managed-grafana/overview)

## Category

`devops`

## Status

`implemented`

## Architecture Overview

```
┌────────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-grafana-dev                                         │
│                                                                         │
│  Azure Managed Grafana: amg-grafana-dev (Standard, Grafana 10)         │
│   ├─ System-Assigned Identity → Monitoring Reader (RG scope)           │
│   └─ Integration: Azure Monitor Workspace (Prometheus)                  │
│                                                                         │
│  Azure Monitor Workspace: amp-grafana-dev                               │
│   └─ Prometheus-compatible metrics ingestion + PromQL query endpoint   │
│                                                                         │
│  Log Analytics Workspace: log-grafana-dev                               │
│   └─ Diagnostic logs, linked to Grafana as data source                 │
└────────────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| Azure Managed Grafana | `amg-{workload}-{env}` | Standard SKU, Grafana 10 |
| Azure Monitor Workspace | `amp-{workload}-{env}` | Prometheus metrics store |
| Log Analytics Workspace | `log-{workload}-{env}` | Log data source |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- Standard SKU required for Azure Monitor workspace integration
- `Microsoft.Dashboard` and `Microsoft.Monitor` providers registered

## Usage

### Terraform

```bash
cd devops/grafana-prometheus
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

```bash
az deployment group create \
  --resource-group rg-grafana-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=grafana
```

## Post-Deploy: Connect Prometheus Data Source

After deployment, Grafana automatically discovers the linked Azure Monitor workspace. To scrape metrics from AKS with managed Prometheus:

```bash
# Enable Azure Monitor managed Prometheus on AKS
az aks update \
  --name <aks-cluster> \
  --resource-group <aks-rg> \
  --enable-azure-monitor-metrics \
  --azure-monitor-workspace-resource-id $(terraform output -raw prometheus_workspace_id)

# Link Grafana to the AKS cluster
az aks update \
  --name <aks-cluster> \
  --resource-group <aks-rg> \
  --grafana-resource-id $(terraform output -raw grafana_id)
```

## Customization

- Set `grafana_admin_object_ids` to assign Grafana Admin role to specific users/groups
- Switch to `Essential` SKU for cost savings (limited features, no SLA)
- Add additional Azure Monitor workspace integrations for multi-cluster Prometheus collection
- Import community dashboards (Kubernetes, Node Exporter) via Grafana UI or API

## Operational Considerations

- Grafana endpoint: `https://<name>.<region>.grafana.azure.com`
- Azure Monitor workspace stores Prometheus metrics for 18 months (default)
- Log Analytics and Prometheus are separate data sources in Grafana — configure both
- Enable Grafana alerting for PromQL-based thresholds in addition to Azure Monitor alerts

## Cost Considerations

- Managed Grafana Standard: ~\$60/month/instance
- Azure Monitor workspace: ~\$0.30/million samples/month
- Log Analytics: ~\$2.76/GB ingested
- Essential SKU: ~\$0/month (limited features, preview)

## Security Considerations

- Grafana uses AAD-based authentication (SSO) — no local user management needed
- System-assigned identity has `Monitoring Reader` role for read-only metrics access
- `api_key_enabled = false` disables legacy API key authentication
- Restrict public network access in production: set `public_network_access_enabled = false`

## Known Gaps / Post-Deploy Steps

- Subscription-scope RBAC for Grafana not included (requires manual post-deploy or separate Bicep `targetScope=subscription`)
- AKS Prometheus scraping configuration not included — enable per-cluster post-deploy
- No pre-configured dashboards — import from grafana.com or configure via Grafana UI

## Next Steps

- Enable AKS managed Prometheus scraping and link to this workspace
- Import Kubernetes/Node Exporter dashboards from grafana.com
- Configure Grafana alerting with PromQL rules for SLO-based alerts
- Restrict public network access and configure Private Link
