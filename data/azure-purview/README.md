# Microsoft Purview

Pattern #187 — Unified data governance and cataloging with Microsoft Purview.

## Overview

Microsoft Purview provides data discovery, classification, lineage, and governance across on-premises, multi-cloud, and SaaS data. System-assigned identity is used for data source scanning.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Purview Account | `Microsoft.Purview/accounts` | Data governance |

## References

- [Microsoft Purview overview](https://learn.microsoft.com/en-us/azure/purview/overview)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-purview-account 0.1.0](https://registry.terraform.io/modules/Azure/avm-res-purview-account/azure/0.1.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
