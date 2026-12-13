# Azure Machine Learning Batch Inference Pipeline

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

> **Source**: [Azure Architecture Center — Batch scoring with Azure Machine Learning](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/machine-learning-batch)
> **Category**: AI & Machine Learning
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

See the [private Azure ML online inference release](online/README.md) for Kubernetes online scoring, model promotion and rollback.

## Overview

Deploys an **Azure Machine Learning batch inference** platform for offline (asynchronous) model scoring at scale. This pattern provisions the AML workspace, a scale-to-zero CPU compute cluster for batch endpoints, ADLS Gen2 storage for input/output data, a Container Registry for model images, Key Vault, and Application Insights for monitoring.

The [order forecasting example](examples/order-forecast/README.md) trains independent store/SKU models, compares them against a last-order baseline, registers versioned models and routes batch requests. It runs locally or on the starter’s Azure ML cluster.

## Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│ Resource Group                                                      │
│                                                                     │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │  Azure Machine Learning Workspace                            │   │
│  │                                                              │   │
│  │  ┌──────────────────────────────────────────────────────┐   │   │
│  │  │  Batch Compute Cluster (cpu-batch-*)                  │   │   │
│  │  │  • Dedicated priority, DS3_v2 (configurable)          │   │   │
│  │  │  • Min nodes: 0 (scale to zero at idle)               │   │   │
│  │  │  • Max nodes: 4 (configurable)                        │   │   │
│  │  │  • Scale-down after 15 min idle                       │   │   │
│  │  └──────────────────────────────────────────────────────┘   │   │
│  │                                                              │   │
│  │  Batch Endpoint → Batch Deployment → Compute Cluster         │   │
│  └────────────┬─────────────────────────────────────────────────┘   │
│               │                                                     │
│  ┌────────────▼────────────────┐  ┌──────────────────────────────┐  │
│  │  ADLS Gen2 (HNS enabled)   │  │  ACR (Basic/Standard)        │  │
│  │  • batch-inputs/            │  │  Model container images      │  │
│  │  • batch-outputs/           │  │  admin_enabled = false       │  │
│  │  • models/                  │  └──────────────────────────────┘  │
│  └─────────────────────────────┘                                    │
│                                                                     │
│  ┌──────────────────┐  ┌───────────────┐  ┌──────────────────────┐ │
│  │  Key Vault (RBAC)│  │ App Insights   │  │ Log Analytics        │ │
│  └──────────────────┘  └───────────────┘  └──────────────────────┘ │
└─────────────────────────────────────────────────────────────────────┘
```

## Batch Inference Flow (SDK v2)

```
1. Upload input data to ADLS (batch-inputs/)
2. Create/update batch endpoint + deployment
3. Invoke batch endpoint → AML schedules job on compute cluster
4. Cluster scales up, runs scoring script across input files
5. Results written to ADLS (batch-outputs/)
6. Cluster scales down to zero after idle timeout
```

## CAF Compliance

| Check | Status |
|-------|--------|
| CAF naming (`aml-`, `st`, `acr`, `kv-`, `log-`, `appi-`) | ✅ |
| 6 mandatory tags | ✅ |
| SystemAssigned managed identity on workspace | ✅ |
| Storage Blob Data Contributor RBAC for workspace | ✅ |
| AcrPull RBAC for workspace | ✅ |
| RBAC on Key Vault | ✅ |
| Diagnostic settings → Log Analytics | ✅ |

## Deployment — Terraform

```bash
cd ai-ml/aml-batch-inference/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

## Deployment — Bicep

Run this example from the starter folder containing this README.

```bash
az group create --name rg-amlbatch-dev --location eastus2
az deployment group create \
  --resource-group rg-amlbatch-dev \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.example.json
```

## Variables

| Name | Default | Description |
|------|---------|-------------|
| `project_name` | — | Lowercase alphanumeric, max 10 chars |
| `environment` | `dev` | `dev` \| `staging` \| `prod` |
| `location` | `eastus2` | Azure region (AML availability varies by region) |
| `compute_cluster_vm_size` | `Standard_DS3_v2` | CPU cluster VM SKU |
| `compute_cluster_min_nodes` | `0` | Scale to zero at idle |
| `compute_cluster_max_nodes` | `4` | Max parallel nodes |
| `acr_sku` | `Basic` | `Basic` for dev; `Premium` for geo-replication |

## Creating a Batch Endpoint (SDK v2)

```python
from azure.ai.ml import MLClient
from azure.ai.ml.entities import BatchEndpoint, BatchDeployment, BatchRetrySettings
from azure.identity import DefaultAzureCredential

ml_client = MLClient(DefaultAzureCredential(), subscription_id, resource_group, workspace_name)

# Create batch endpoint
endpoint = BatchEndpoint(name="my-batch-endpoint")
ml_client.batch_endpoints.begin_create_or_update(endpoint).result()

# Create batch deployment
deployment = BatchDeployment(
    name="my-deployment",
    endpoint_name="my-batch-endpoint",
    model="azureml:my-model:1",
    compute="cpu-batch-myproject",
    mini_batch_size=10,
    output_action="append_row",
    retry_settings=BatchRetrySettings(max_retries=3, timeout=30),
)
ml_client.batch_deployments.begin_create_or_update(deployment).result()
```

## References

- [Batch scoring with Azure Machine Learning](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/machine-learning-batch)
- [AML batch endpoints documentation](https://learn.microsoft.com/en-us/azure/machine-learning/concept-endpoints-batch)
- [Azure ML SDK v2 batch endpoints](https://learn.microsoft.com/en-us/azure/machine-learning/how-to-use-batch-endpoint)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-machinelearningservices-workspace 0.10.0](https://registry.terraform.io/modules/Azure/avm-res-machinelearningservices-workspace/azurerm/0.10.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/aml-batch-inference/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/machine-learning-services/workspace 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/machine-learning-services/workspace/0.15.0/avm/res/machine-learning-services/workspace).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Timestamped video analysis

Train and register a small classifier, score a video on the batch cluster and join its predictions to named time intervals. The example includes separate identity-based input and output datastores and a lossless local fixture with a deliberate gap. [Video workflow and acceptance checks](examples/video-analysis/README.md)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.17 | $5.07 | $60.81 |
| Including example usage | $0.62 | $18.90 | $226.77 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
