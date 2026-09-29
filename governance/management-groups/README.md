# Azure Management Groups

Pattern #172 — CAF enterprise-scale management group hierarchy.

## Overview

Azure Management Groups provide governance scope above subscriptions. This pattern implements the CAF enterprise-scale hierarchy: Platform, Workloads, Sandbox, and Decommissioned management groups under the Tenant Root.

## Architecture

```
Tenant Root Group
├── mg-contoso-platform       (connectivity, identity, management)
├── mg-contoso-workloads      (production, non-production)
├── mg-contoso-sandbox        (experimentation)
└── mg-contoso-decommissioned (retiring subscriptions)
```

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Platform MG | `Microsoft.Management/managementGroups` | Platform subscriptions |
| Workloads MG | `Microsoft.Management/managementGroups` | Application workloads |
| Sandbox MG | `Microsoft.Management/managementGroups` | Developer sandboxes |
| Decommissioned MG | `Microsoft.Management/managementGroups` | Retiring subscriptions |

## Prerequisites

- Must run with tenant-level permissions (`User Access Administrator` or `Owner` on Tenant Root)

## Usage

### Terraform
```bash
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
```

### Bicep (tenant scope)
```bash
az deployment tenant create \
  --location eastus2 \
  --template-file bicep/main.bicep
```

## References

- [Azure Management Groups overview](https://learn.microsoft.com/en-us/azure/governance/management-groups/overview)
- [CAF enterprise-scale hierarchy](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/landing-zone/design-area/resource-org-management-groups)
