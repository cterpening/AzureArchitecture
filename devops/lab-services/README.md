# Azure Lab Services

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Terraform diagnostic export

The service documents per-user usage in the lab portal. The Azure Monitor indexes do not confirm log or metric export for the exact ARM type `Microsoft.LabServices/labs`. The default keeps the workspace and skips the resource-level diagnostic setting. [Service monitoring documentation](https://learn.microsoft.com/azure/lab-services/tutorial-track-usage) · [Azure resource log index](https://learn.microsoft.com/azure/azure-monitor/reference/logs-index) · [Azure metrics index](https://learn.microsoft.com/azure/azure-monitor/reference/metrics-index)

For an existing Azure Lab Services resource, use `az monitor diagnostic-settings categories list --resource <resource-id> -o json`. Review metric export eligibility as well as the returned category names and groups. To enable an export, supply `resource_diagnostic_categories` with the confirmed `log_categories` or `log_groups`, and any confirmed `metrics`. Terraform reads the categories for that exact resource and checks the selection before submitting it. An unavailable API, missing permission, or rejected category requires investigation. [Category discovery](https://learn.microsoft.com/cli/azure/monitor/diagnostic-settings/categories#az-monitor-diagnostic-settings-categories-list)

**Existing Terraform state:** Before the first upgrade plan, inspect `azurerm_monitor_diagnostic_setting.main[0]` in state and the setting in Azure. Supply its current, supported categories to retain the same address. Leaving the new input null plans removal of a previously managed setting. Confirm continued collection before approving any removal. Setting `enable_monitoring=false` still disables all optional Terraform monitoring.

Azure Lab Services is restricted to eligible existing subscriptions and retires June 28, 2027. Confirm prior subscription usage before using this sample. Choose a replacement based on lab scheduling, student identity and VM isolation requirements. [Microsoft retirement guide](https://learn.microsoft.com/en-us/azure/lab-services/retirement-guide)

Pattern #167 — On-demand lab environments for training and education using Azure Lab Services.

The [Bicep template](bicep/main.bicep) requires the secure parameter `adminPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Overview

Azure Lab Services enables educators and trainers to create managed lab environments with pre-configured VMs. This pattern deploys a Lab Plan and a Lab with Windows Server VMs.

## Architecture

- **Lab Plan** — Shared configuration for allowed regions, auto-shutdown, and connection profiles
- **Lab** — Individual lab with VM template, user quota, and security settings
- **VMs** — Spawned from the lab template on student registration

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |
| Lab Plan | `Microsoft.LabServices/labPlans` | Shared config |
| Lab | `Microsoft.LabServices/labs` | Lab environment |

## Notes

The original Terraform starter uses AzureRM 3.117.1 for `azurerm_lab_service_plan` and `azurerm_lab_service_lab`. Both workload resources are absent from AzureRM 4.58.0, 4.81.0 and 5.16.0. Its opt-in diagnostic export therefore uses the 3.x `metric` block.

## Usage

### Terraform
```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=terraform init
terraform -chdir=terraform plan
terraform -chdir=terraform apply
```

### Bicep
```bash
az deployment group create \
  --resource-group rg-labsvc-dev \
  --template-file bicep/main.bicep
```

## References

- [Azure Lab Services overview](https://learn.microsoft.com/en-us/azure/lab-services/lab-services-overview)
- [Lab Plans](https://learn.microsoft.com/en-us/azure/lab-services/concept-lab-plan)

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.LabServices/labs.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.LabServices/labs.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
