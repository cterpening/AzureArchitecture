# Azure Data Factory

Pattern #186 — Serverless data integration and ETL/ELT pipelines with Azure Data Factory.

## Overview

Azure Data Factory provides cloud-scale data movement, transformation, and orchestration. System-assigned identity enables secure access to data stores.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Data Factory | `Microsoft.DataFactory/factories` | ETL/ELT pipelines |

## References

- [Azure Data Factory overview](https://learn.microsoft.com/en-us/azure/data-factory/introduction)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-datafactory-factory 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-datafactory-factory/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
