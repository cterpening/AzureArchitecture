# Architecture: Azure Monitor SIEM with Microsoft Sentinel

## Pattern Reference

- **Source**: [Microsoft Sentinel overview](https://learn.microsoft.com/en-us/azure/sentinel/overview)
- **Category**: Security / SIEM-SOAR
- **Pattern ID**: #44

## Components

| Resource | Purpose |
|----------|---------|
| Log Analytics Workspace | Sentinel data store (dedicated workspace pattern) |
| Microsoft Sentinel | SIEM + SOAR onboarded onto workspace |
| Scheduled Analytics Rule | Custom KQL detection logic (brute force example) |
| Watchlist | Enrichment reference data (Trusted IPs) |
| Automation Account | Playbook execution (Logic Apps can also be used) |

## Security Architecture

```
Data Sources (connectors)
├── Azure Active Directory Sign-in Logs
├── Azure Activity Logs
├── Microsoft Defender for Cloud
├── Custom Syslog / CEF sources
└── Third-party connectors (Fortinet, Palo Alto, etc.)
         │
         ▼
Sentinel Log Analytics Workspace
├── Analytics Rules (scheduled, ML, fusion, NRT)
├── Incidents → Investigation Graph
├── Watchlists (enrichment)
└── SOAR Playbooks (Logic Apps / Automation Account)
         │
         ▼
Response Actions
├── Block user / reset MFA
├── Isolate endpoint (Defender for Endpoint)
└── Open ITSM ticket (ServiceNow, Jira)
```

## Analytics Rules

| Rule | Type | Severity | Query Period |
|------|------|----------|--------------|
| Brute Force Sign-in | Scheduled (KQL) | High | 1 hour |

Additional rules to add per environment:
- Impossible travel detection
- New admin account creation
- Mass download from SharePoint
- Azure resource deletion surge

## Data Connectors (Not Provisioned — Register Post-Deploy)

Data connectors are configured via the Sentinel portal or separate Terraform resources:
```hcl
resource "azurerm_sentinel_data_connector_azure_active_directory" "aad" {
  name                       = "aad-connector"
  log_analytics_workspace_id = azurerm_sentinel_log_analytics_workspace_onboarding.main.workspace_id
}
```

## CAF Tag Mapping

| Tag | Value |
|-----|-------|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | **Restricted** (elevated for SOC workloads) |
