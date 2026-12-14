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

## Model and measure API capacity

Run a local product lookup with one service slot, then repeat the same workload with two slots. The experiment starts its own HTTP service on loopback. Each of two clients looks up the same product 12 times and validates the returned price and SKU. It records successful requests per second, the fraction of attempts that returned the expected product, and the nearest-rank p95 latency across all attempts. This implements the performance-modeling exercise in Microsoft's scalable API scenario. The article also covers Azure ingress, AKS autoscaling and production telemetry. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/scalable-apps-performance-modeling-site-reliability)

From this starter folder, run with Python 3.10 or newer. Choose a new filename for each measurement.

```sh
python examples/capacity/experiment.py --output capacity-run.json
python -m unittest discover -s examples/capacity
```

The [workload profile](terraform/capacity-profile.json) assumes 30 ms of service time per lookup. The modeled ceiling is `min(clients, service slots) / service time in seconds`, or 33.3 and 66.7 requests per second. The target is 40 successful requests per second, 100% successful lookups and p95 at or below 100 ms. Compare `modeled_ceiling_rps`, `goodput_rps` and `slo_checks` for the two trials in the report. One slot falls short of the throughput target by design. The second trial shows whether the extra capacity is sufficient on your machine. Scheduling and HTTP overhead affect the measurements.

To retain results in Azure, set `enable_capacity_reports = true` in native Terraform or `enableCapacityReports=true` in either Bicep implementation. This adds a private `capacity-reports` container in the existing storage account and records the workload profile in its metadata. An identity with Blob Data Contributor access to that container can upload each report using a unique blob name. Substitute your account name and the report's `run_id` below.

```sh
az storage blob upload --auth-mode login --account-name <storage-account> --container-name capacity-reports --file capacity-run.json --name <run-id>.json --overwrite false
```

The local checks cover both Terraform mock plans, both evaluated Bicep configurations and successful and failed SLO evaluations. Azure resource creation, report uploads and measurements on deployed applications require a target environment.

```sh
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
```

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $1.28 | $39.03 | $468.41 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
