# Pattern #104 — Azure Load Testing

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

## Overview

Deploys an **Azure Load Testing** service instance with a storage account for hosting JMX test scripts and a Log Analytics workspace for observability. The deploying identity receives the **Load Test Contributor** role for managing test runs.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Container for all resources |
| Log Analytics Workspace | `law-<project>-<suffix>` | Central log store |
| Azure Load Test | `alt-<project>-<suffix>` | Load testing orchestration |
| Storage Account | `st<project><suffix>` | JMX script and artifact store |
| Storage Container | `test-scripts` | Blob container for test scripts |
| Role Assignment | Load Test Contributor | Grants deployer test management |

## Prerequisites

- Azure subscription with `Microsoft.LoadTestService` resource provider registered
- The deploying identity must have **Contributor** or **Owner** on the subscription

## Usage

### Terraform

```hcl
module "load_testing" {
  source       = "./devops/azure-load-testing/terraform"
  project_name = "myproject"
  environment  = "dev"
  owner        = "perf-team"
  cost_center  = "CC-1002"
}
```

### Bicep

```bash
az deployment group create \
  --resource-group rg-myproject \
  --template-file bicep/main.bicep \
  --parameters projectName=myproject environment=dev \
               owner=perf-team costCenter=CC-1002 \
               deployingPrincipalId=$(az ad signed-in-user show --query id -o tsv)
```

## Inputs

| Variable | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name, max 14 chars |
| `environment` | string | — | Environment label |
| `location` | string | `eastus` | Azure region |
| `log_retention_days` | number | `30` | Log retention in days |
| `owner` | string | — | Owner tag |
| `cost_center` | string | — | Cost center tag |

## Outputs

| Output | Description |
|---|---|
| `load_test_id` | Azure resource ID of the load test |
| `storage_account_name` | Storage account for JMX scripts |
| `log_analytics_workspace_id` | Workspace resource ID |

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/azure-load-testing/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/load-test-service/load-test 0.4.4](https://github.com/Azure/bicep-registry-modules/tree/avm/res/load-test-service/load-test/0.4.4/avm/res/load-test-service/load-test).

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.LoadTestService/loadTests.
