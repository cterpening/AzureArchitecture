# MLOps v2 on Azure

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

## Usage — Terraform

```bash
cd ai-ml/mlops-v2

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
