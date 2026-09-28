# Azure Site Recovery (ASR) — Disaster Recovery Pattern

## Overview
Azure Site Recovery provides orchestrated replication, failover, and failback for Azure VMs across regions, enabling business continuity with RPOs as low as 30 seconds.

## Architecture

```
Primary Region (eastus2)          Secondary Region (westus2)
┌──────────────────────┐          ┌──────────────────────────────────┐
│  Virtual Network     │          │  Recovery Services Vault (ASR)   │
│  10.0.0.0/16         │──ASR────▶│  ┌──────────────────────────┐    │
│                      │          │  │  Replication Policy (24h) │    │
│  Source VMs          │          │  │  Fabric (primary)         │    │
│  (replicated)        │          │  │  Fabric (secondary)       │    │
└──────────────────────┘          │  │  Protection Containers    │    │
                                  │  │  Container Mapping        │    │
                                  │  └──────────────────────────┘    │
                                  │                                   │
                                  │  Virtual Network (recovery)       │
                                  │  10.1.0.0/16                      │
                                  │                                   │
                                  │  Log Analytics Workspace          │
                                  └──────────────────────────────────┘
```

## Components

| Resource | Purpose |
|---|---|
| Recovery Services Vault | ASR configuration and orchestration host |
| Site Recovery Fabrics | Azure region fabric registration |
| Protection Containers | Container grouping for replicated items |
| Replication Policy | RPO (24h) and snapshot frequency (1h) |
| Container Mapping | Source-to-target container relationship |
| Network Mapping | Source VNet to recovery VNet mapping |
| Log Analytics Workspace | Vault diagnostics and alerting |

## CAF Naming
- Recovery Vault: `rsv-asr-<env>-asr`
- Resource Groups: `rg-asr-<env>-primary` / `rg-asr-<env>-secondary`
- VNets: `vnet-asr-<env>-primary` / `vnet-asr-<env>-secondary`
- Log Analytics: `law-asr-<env>-dr`

## Deployment

### Terraform
```bash
cd devops/site-recovery
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep
```bash
az deployment group create \
  --resource-group rg-asr-prod-secondary \
  --template-file bicep/main.bicep \
  --parameters environment=prod
```

## Post-Deploy: Enable VM Replication
After infrastructure is provisioned, enable replication for each VM:
```bash
az site-recovery protected-item create \
  --resource-group rg-asr-prod-secondary \
  --vault-name rsv-asr-prod-asr \
  --fabric-name fabric-primary \
  --protection-container pc-primary \
  --name vm-replicated-01 \
  --policy-id <policy-id>
```

## Tags Applied
| Tag | Value |
|---|---|
| Environment | prod |
| Workload | site-recovery |
| ManagedBy | Terraform / Bicep |
| Owner | platform-team@example.com |
| CostCenter | CC-DR-001 |
| DataClassification | Internal |
