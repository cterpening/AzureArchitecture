# Microsoft Fabric Analytics Platform

> **Source**: [Azure Architecture Center — Microsoft Fabric analytics](https://learn.microsoft.com/en-us/azure/architecture/data-guide/fabric/fabric-where-to-start)
> **Category**: Data
> **CAF Aligned**: ✅ | **Terraform**: ✅ (partial) | **Bicep**: ✅

## Overview

Deploys a **Microsoft Fabric Analytics** platform — Fabric capacity (F2–F2048), ADLS Gen2 OneLake companion storage, Log Analytics, and managed identity.

> **Note on Terraform**: The `hashicorp/azurerm` provider (v3.x) does not yet include `azurerm_fabric_capacity`. The Terraform module provisions supporting infrastructure (ADLS Gen2, Log Analytics, managed identity). The Fabric capacity itself is provisioned via `bicep/main.bicep` using `Microsoft.Fabric/capacities@2023-11-01`.

## Resources Deployed

- Microsoft Fabric Capacity (Bicep only — F2 default)
- ADLS Gen2 storage (raw + curated containers) — OneLake companion
- Log Analytics Workspace
- User-assigned Managed Identity
- Key Vault (Bicep)

## CAF Compliance

- **Naming**: `fabric-`, `st`, `log-`, `id-`, `kv-`
- **Tags**: 6 mandatory (DataClassification=Confidential)
- **Identity**: Storage Blob Data Contributor

## Deployment

```bash
# Supporting infrastructure (Terraform)
cd data/microsoft-fabric-analytics
terraform init && terraform apply

# Fabric capacity + Key Vault (Bicep)
az group create --name rg-fabric-dev --location eastus
az deployment group create \
  --resource-group rg-fabric-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=fabric environment=dev \
               fabricAdminEmail=admin@yourorg.com
```

## References

- [Microsoft Fabric documentation](https://learn.microsoft.com/en-us/fabric/)
- [Fabric capacity planning](https://learn.microsoft.com/en-us/fabric/admin/capacity-planning)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Terraform monitoring upgrade

Terraform exports account transaction metrics and enables read, write and delete logs on the storage service endpoints used by this starter. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)
