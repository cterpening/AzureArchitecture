# Azure Backup and Disaster Recovery

## Overview

Deploys a complete **Azure Backup and Disaster Recovery** solution with dual Recovery Services Vaults across primary and secondary regions, an Azure VM Backup Policy (daily/weekly/monthly retention), and Azure Site Recovery infrastructure for VM replication failover.

## Architecture

```
Primary Region (eastus)                    DR Region (westus)
├── Resource Group                          ├── Resource Group (DR)
│   ├── Recovery Services Vault (primary)   │   ├── Recovery Services Vault (DR)
│   │   └── Backup Policy: VM Daily         │   │   ├── Site Recovery Fabric (primary)
│   └── Log Analytics Workspace             │   │   ├── Site Recovery Fabric (DR)
│                                           │   │   ├── Protection Container (primary)
│                                           │   │   └── Protection Container (DR)
```

## CAF Compliance

| Check | Status |
|-------|--------|
| Naming convention (rsv-, bp-, log-) | ✅ |
| All 6 mandatory tags | ✅ |
| System-assigned managed identity on vaults | ✅ |
| Soft delete enabled on vaults | ✅ |
| Diagnostic settings → Log Analytics | ✅ |
| Dual-region (primary + DR) | ✅ |

## Usage

### Terraform

```hcl
terraform init
terraform plan -var="project_name=mybkup" \
  -var="location=eastus" \
  -var="dr_location=westus"
terraform apply -var="project_name=mybkup"
```

### Bicep

```bash
az group create --name rg-mybkup-prod --location eastus
az deployment group create \
  --resource-group rg-mybkup-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=mybkup drLocation=westus
```

## Variables

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `project_name` | string | — | Project name (lowercase alphanumeric, max 12) |
| `environment` | string | `prod` | dev / staging / prod |
| `location` | string | `eastus` | Primary Azure region |
| `dr_location` | string | `westus` | DR Azure region (paired region recommended) |
| `backup_retention_days` | number | `30` | Daily backup retention in days |
| `backup_weekly_count` | number | `12` | Weekly backup count |
| `backup_monthly_count` | number | `12` | Monthly backup count |
| `log_retention_days` | number | `90` | Log Analytics retention |

## References

- [Azure Backup documentation](https://learn.microsoft.com/en-us/azure/backup/backup-overview)
- [Azure Site Recovery overview](https://learn.microsoft.com/en-us/azure/site-recovery/site-recovery-overview)
- [Business continuity architecture](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/business-continuity-compliance-automation)
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/)
