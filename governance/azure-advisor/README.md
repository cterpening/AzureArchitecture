# Azure Advisor + Recommendations

Pattern #169 — Proactive governance using Azure Advisor recommendation alerts.

## Overview

Azure Advisor analyzes your configurations and usage telemetry to offer personalized, actionable recommendations. This pattern wires up Monitor Action Groups and Activity Log Alerts so Advisor recommendations trigger email notifications.

## Architecture

- **Log Analytics Workspace** — Centralized log store
- **Action Group** — Email notification target
- **Activity Log Alert** — Fires on Advisor recommendation events

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |
| Log Analytics | `Microsoft.OperationalInsights/workspaces` | Log store |
| Action Group | `Microsoft.Insights/actionGroups` | Alert routing |
| Activity Log Alert | `Microsoft.Insights/activityLogAlerts` | Advisor trigger |

## Usage

### Terraform
```bash
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
```

### Bicep
```bash
az deployment group create \
  --resource-group rg-advisor-dev \
  --template-file bicep/main.bicep
```

## References

- [Azure Advisor overview](https://learn.microsoft.com/en-us/azure/advisor/advisor-overview)
- [Advisor alerts](https://learn.microsoft.com/en-us/azure/advisor/advisor-alerts-portal)
