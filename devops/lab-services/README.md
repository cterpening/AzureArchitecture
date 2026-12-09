# Azure Lab Services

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

`azurerm_lab_service_plan` and `azurerm_lab_service_lab` are deprecated in 3.x (Lab Services retiring 2027). Still valid for the pattern.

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
  --resource-group rg-labsvc-dev \
  --template-file bicep/main.bicep
```

## References

- [Azure Lab Services overview](https://learn.microsoft.com/en-us/azure/lab-services/lab-services-overview)
- [Lab Plans](https://learn.microsoft.com/en-us/azure/lab-services/concept-lab-plan)

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.
