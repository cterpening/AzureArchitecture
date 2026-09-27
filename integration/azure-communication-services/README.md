# Azure Communication Services

## Overview

Deploys **Azure Communication Services (ACS)** and **Azure Email Communication Services**, providing cloud-native communication APIs for SMS, voice calling, video, chat, and email embedded in applications.

## Architecture

```
Resource Group
├── Azure Communication Services (global, data location: United States)
├── Azure Email Communication Services (global)
└── Log Analytics Workspace (supporting diagnostics)
```

## CAF Compliance

| Check | Status |
|-------|--------|
| Naming convention (acs-, acsemail-, log-) | ✅ |
| All 6 mandatory tags | ✅ |
| Sensitive output marked sensitive | ✅ |

> **Note**: ACS and Email Communication Services are global resources — the `location` property must always be `global`. Log Analytics is regional.

## Usage

### Terraform

```hcl
terraform init
terraform plan -var="project_name=myapp"
terraform apply -var="project_name=myapp"
```

### Bicep

```bash
az group create --name rg-myapp-dev --location eastus
az deployment group create \
  --resource-group rg-myapp-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp
```

## Variables

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `project_name` | string | — | Project name (lowercase alphanumeric, max 12) |
| `environment` | string | `dev` | dev / staging / prod |
| `location` | string | `eastus` | Azure region (for Log Analytics) |
| `log_retention_days` | number | `30` | Log Analytics retention |
| `owner` | string | `App-Team` | Owner tag |
| `cost_center` | string | `Engineering` | Cost center tag |

## References

- [Azure Communication Services overview](https://learn.microsoft.com/en-us/azure/communication-services/overview)
- [Email Communication Services](https://learn.microsoft.com/en-us/azure/communication-services/concepts/email/email-overview)
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/)
