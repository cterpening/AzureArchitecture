# MLOps v2 on Azure

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

> ℹ️ **SDK Note**: This pattern is aligned with the **Azure Machine Learning SDK v2** (`azure-ai-ml`) and CLI v2 (`az ml`). The legacy SDK v1 (`azureml-sdk`, `azureml-pipeline-*`) is in maintenance mode — all new MLOps pipelines should use SDK v2 or the YAML-based CLI v2 workflow.

Terraform + Bicep implementation of the [MLOps v2 architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/machine-learning-operations-v2) from the Azure Architecture Center.

## Architecture Overview

This implementation provisions the core infrastructure for a classical ML operations platform covering the full MLOps lifecycle:

- **Data estate** — ADLS Gen2 storage with raw, processed, and model containers
- **Model development (inner loop)** — Azure ML workspace, compute cluster, optional compute instance
- **Model deployment (outer loop)** — Container registry for model image versioning
- **Observability** — Application Insights, Log Analytics, diagnostic settings on all resources
- **Security** — Key Vault (RBAC mode), SystemAssigned managed identities, least-privilege role assignments

## Resources Created

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `azurerm_resource_group` | Isolation boundary |
| AML Workspace | `azurerm_machine_learning_workspace` | Central ML platform |
| Compute Cluster | `azurerm_machine_learning_compute_cluster` | Scalable training (scale-to-zero) |
| Compute Instance | `azurerm_machine_learning_compute_instance` | Interactive dev (optional) |
| Storage Account | `azurerm_storage_account` | ADLS Gen2 data lake |
| Container Registry | `azurerm_container_registry` | Model container images |
| Key Vault | `azurerm_key_vault` | Secrets (RBAC mode) |
| Application Insights | `azurerm_application_insights` | ML experiment tracking |
| Log Analytics | `azurerm_log_analytics_workspace` | Centralized logging |

## SDK Version Guidance

| Tool | Recommended | Legacy (maintenance only) |
|------|-------------|--------------------------|
| Python SDK | `azure-ai-ml` (SDK v2) | `azureml-sdk` (SDK v1) |
| CLI | `az ml` (CLI v2) | `az ml` CLI v1 extension |
| Pipelines | `@pipeline` decorator (SDK v2) | `azureml.pipeline.steps` (SDK v1) |
| Environments | `azure.ai.ml.entities.Environment` | `azureml.core.Environment` |

Install SDK v2:
```bash
pip install azure-ai-ml azure-identity
```

Reference: [What is Azure Machine Learning CLI and SDK v2?](https://learn.microsoft.com/en-us/azure/machine-learning/concept-v2)

## Usage — Terraform

```bash
cd ai-ml/mlops-v2/terraform

cp terraform.tfvars.example terraform.tfvars
# edit terraform.tfvars

terraform init
terraform plan
terraform apply
```

## Usage — Bicep

```bash
cd ai-ml/mlops-v2/bicep

az deployment sub create \
  --location eastus2 \
  --template-file main.bicep \
  --parameters @parameters.example.json
```

## Variables

| Variable | Default | Description |
|---|---|---|
| `project_name` | required | Project identifier (≤10 chars) |
| `environment` | required | `dev`, `staging`, or `prod` |
| `location` | `eastus2` | Azure region |
| `compute_cluster_vm_size` | `Standard_DS3_v2` | Training cluster VM SKU |
| `compute_cluster_vm_priority` | `Dedicated` | `Dedicated` or `LowPriority` |
| `compute_cluster_min_nodes` | `0` | Minimum nodes (0 = scale to zero) |
| `compute_cluster_max_nodes` | `4` | Maximum nodes |
| `enable_compute_instance` | `false` | Provision interactive dev node |
| `acr_sku` | `Basic` | ACR tier |
| `log_retention_days` | `30` | Log Analytics retention |

## CAF Compliance

- Naming follows `{type}-{workload}-{env}-{suffix}` pattern
- All 6 mandatory tags applied: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`
- SystemAssigned managed identity on all ML resources
- RBAC authorization on Key Vault (no access policies)
- Purge protection enabled on Key Vault
- Diagnostic settings on AML workspace, Key Vault, Storage blob, ACR
- `admin_enabled = false` on ACR

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-machinelearningservices-workspace 0.10.0](https://registry.terraform.io/modules/Azure/avm-res-machinelearningservices-workspace/azurerm/0.10.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/mlops-v2/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/machine-learning-services/workspace 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/machine-learning-services/workspace/0.15.0/avm/res/machine-learning-services/workspace).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` and `Transaction` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.67 | $20.28 | $243.31 |
| Including example usage | $1.13 | $34.29 | $411.48 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
