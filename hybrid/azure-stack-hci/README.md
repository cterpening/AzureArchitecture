# Azure Stack HCI

## Summary

Implements the [Azure Stack HCI](https://learn.microsoft.com/en-us/azure-stack/hci/overview) hybrid infrastructure pattern — a hyperconverged infrastructure (HCI) solution that runs on-premises while being managed and billed through Azure. The IaC provisions the Azure-side cluster object and supporting resources (Key Vault, Log Analytics).

> ⚠️ **Hardware Prerequisites**: Azure Stack HCI requires validated hardware (HCI catalog) running on-premises, registered with Azure Arc. The `azurerm_stack_hci_cluster` resource represents the Azure ARM projection of an Arc-registered cluster. This pattern **validates correctly** but requires physical hardware to apply.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-stack-hci-baseline>
- **Article Title**: Azure Stack HCI baseline reference architecture

## Category

`hybrid`

## Status

✅ implemented

## Architecture Overview

- **Azure Stack HCI Cluster** — Arc-registered cluster representing validated on-premises HCI hardware
- **Key Vault** — secrets and certificates for HCI deployment (Active Directory credentials, certificates)
- **Log Analytics** — Azure Monitor integration for HCI cluster health and event logs
- System-assigned managed identity on the cluster for Azure service integration

## Prerequisites

1. Validated HCI hardware from the [Azure Stack HCI Catalog](https://hcicatalog.azurewebsites.net/)
2. Register nodes with Azure Arc: `Register-AzStackHCI`
3. `Microsoft.AzureStackHCI` resource provider registered

## Usage — Terraform

```bash
cd hybrid/azure-stack-hci
terraform init
terraform plan -var="project_name=myhci" -var="environment=prod"
terraform apply -var="project_name=myhci" -var="environment=prod"
```

## Cost Considerations

- Azure Stack HCI: billed per physical core per month (~$0.0138/core-hour with Azure Hybrid Benefit)
- Host hardware: purchased/leased separately
- Azure Arc management: ~$46/server/month for Arc-enabled servers

## Known Gaps

- HCI deployment (new 23H2+ API) not configured — requires additional `Microsoft.AzureStackHCI/deploymentSettings`
- AKS on HCI not configured — add `Microsoft.HybridContainerService` resources
- Azure Virtual Desktop on HCI not configured
