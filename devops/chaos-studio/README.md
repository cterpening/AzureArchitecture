# Azure Chaos Studio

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
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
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
