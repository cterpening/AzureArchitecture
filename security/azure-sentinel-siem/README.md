# Azure Monitor SIEM with Microsoft Sentinel

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Overview

Deploys **Microsoft Sentinel** on a dedicated Log Analytics workspace for cloud-native SIEM and SOAR. Includes a scheduled analytics rule for brute-force detection, a Sentinel Watchlist, and an Azure Automation Account for playbook-driven incident response.

## Architecture

```
Resource Group
├── Log Analytics Workspace (Sentinel-dedicated, 90-day retention)
│   └── Microsoft Sentinel (onboarded)
│        ├── Scheduled Analytics Rule (brute force sign-in)
│        └── Watchlist (Trusted IP Ranges)
└── Azure Automation Account (playbook orchestration, SystemAssigned identity)
```

## CAF Compliance

| Check | Status |
|-------|--------|
| Naming convention (law-sentinel-, auto-sentinel-) | ✅ |
| All 6 mandatory tags (DataClassification=Restricted) | ✅ |
| System-assigned managed identity on Automation | ✅ |
| Diagnostic settings on Automation → Sentinel workspace | ✅ |
| 90-day minimum retention | ✅ |

## Usage

### Terraform

```hcl
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=mysoc"
terraform -chdir=terraform apply -var="project_name=mysoc"
```

### Bicep

```bash
az group create --name rg-mysoc-dev --location eastus
az deployment group create \
  --resource-group rg-mysoc-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=mysoc
```

## Variables

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `project_name` | string | — | Project name (lowercase alphanumeric, max 12) |
| `environment` | string | `dev` | dev / staging / prod |
| `location` | string | `eastus` | Azure region |
| `log_retention_days` | number | `90` | Log retention (min 30) |
| `owner` | string | `Security-Team` | Owner tag |
| `cost_center` | string | `Security` | Cost center tag |

## References

- [Microsoft Sentinel overview](https://learn.microsoft.com/en-us/azure/sentinel/overview)
- [Sentinel analytics rules](https://learn.microsoft.com/en-us/azure/sentinel/detect-threats-built-in)
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.SecurityInsights/onboardingStates.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.SecurityInsights/onboardingStates.

## Approved incident response

An incident-triggered Logic App and Automation runbook restrict access to one pilot application after independent approval. The receipt records the decision, denied writes and completed recovery. [Deploy and exercise the response](incident-response/README.md)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $1.60 | $48.60 | $583.20 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
