# Azure Chaos Studio

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #166 — Resilience testing via chaos engineering using Azure Chaos Studio.

## Overview

Azure Chaos Studio helps you measure, understand, and improve resilience of cloud applications by deliberately injecting faults. This pattern deploys the experiment infrastructure with a system-assigned managed identity.

## Architecture

- **Chaos Experiment** — Defines fault injection steps and branches
- **Targets** — Azure resources enrolled as chaos targets
- **Capabilities** — Specific fault types enabled per target
- **VNet** — Sample target resource for network experiments

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |
| Virtual Network | `Microsoft.Network/virtualNetworks` | Sample target |
| Chaos Experiment | `Microsoft.Chaos/experiments` | Experiment definition |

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
  --resource-group rg-chaos-dev \
  --template-file bicep/main.bicep
```

## References

- [Azure Chaos Studio overview](https://learn.microsoft.com/en-us/azure/chaos-studio/chaos-studio-overview)
- [Chaos experiment concepts](https://learn.microsoft.com/en-us/azure/chaos-studio/chaos-studio-chaos-experiments)

## Terraform diagnostics

With monitoring enabled, Terraform sends ExperimentOrchestration logs from the deployed Chaos experiment to the workspace. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Changing the target resource ID can replace the managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

Run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate` and `terraform -chdir=terraform test` locally. The diagnostic mock plans use Terraform CLI 1.11 or newer for plan-time ID overrides.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.Chaos/experiments.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Chaos/experiments.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
