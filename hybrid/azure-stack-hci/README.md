# Azure Stack HCI

The [AKS baseline on Azure Local](aks-baseline/) provisions an Arc-managed Kubernetes cluster through an existing custom location and logical network.

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

The [AKS workload cluster and GitOps release](aks-local/README.md) adds an Arc-managed Kubernetes cluster on a prepared Azure Local site and a stateful application that Flux deploys from Git.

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
cd hybrid/azure-stack-hci/terraform
terraform init
terraform plan -var="project_name=myhci" -var="environment=prod"
terraform apply -var="project_name=myhci" -var="environment=prod"
```

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Logs or secrets only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Logs or secrets only | $0.45 | $13.83 | $165.96 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Count the physical cores on every Azure Local host. Confirm license coverage and whether [Azure Hybrid Benefit](https://learn.microsoft.com/en-us/azure/azure-local/concepts/azure-hybrid-benefit) is active. For eligible systems it waives the Azure Local host service fee and Windows Server guest subscription fee.
- Budget separately for purchased or leased hardware, workloads and other Azure services.
- [Azure Arc core inventory and management](https://azure.microsoft.com/en-us/pricing/details/azure-arc/core-control-plane/) are free. Price each enabled management, monitoring or security service using its plan and any included benefits. Check for overlap with the log ingestion above.

## Known Gaps

- Validate the physical installation after generating settings for a three- or four-node site. [Switchless storage companion](switchless/README.md)
- Azure Virtual Desktop on HCI not configured

## AVM compatibility

**Bicep.** The source registers an Azure Stack HCI cluster with a system identity and empty properties. All 19 published cluster modules are full provisioning modules requiring deployment settings and/or provider identity outside the starter contract. [Source 1](https://github.com/Azure/bicep-registry-modules/blob/avm/res/azure-stack-hci/cluster/0.6.0/avm/res/azure-stack-hci/cluster/main.bicep) · [Source 2](https://mcr.microsoft.com/v2/bicep/avm/res/azure-stack-hci/cluster/tags/list)

**Terraform.** The baseline registers an existing Azure Stack HCI cluster. The published AVM provisions a physical Azure Local system and requires servers, AD identity, OU and domain, networking, host and service credentials.
