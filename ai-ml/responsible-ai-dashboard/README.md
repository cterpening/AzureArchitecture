# Azure Responsible AI Governance Dashboard

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Infrastructure for the **Azure Machine Learning Responsible AI (RAI) Dashboard** — a model-agnostic toolset that generates fairness analysis, error analysis, interpretability (SHAP/LIME), causal analysis, and counterfactual explanations for any ML model trained in Azure Machine Learning. The RAI dashboard surfaces inside AML Studio and can be exported as a PDF governance report.

## Source Reference

- [Responsible AI dashboard overview](https://learn.microsoft.com/en-us/azure/machine-learning/concept-responsible-ai-dashboard)
- [Build a RAI dashboard in AML](https://learn.microsoft.com/en-us/azure/machine-learning/how-to-responsible-ai-dashboard)
- [Microsoft Responsible AI principles](https://www.microsoft.com/en-us/ai/responsible-ai)

## Category

`ai-ml`

## Status

✅ Implemented

## Architecture Overview

```
┌────────────────────────────────────────────────────────────────┐
│  Azure Machine Learning Workspace                               │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐  │
│  │  RAI Dashboard Pipeline (AML Pipeline Job)              │  │
│  │                                                         │  │
│  │  RAIInsights component                                  │  │
│  │  ├── Fairness analysis (demographic parity, EO)        │  │
│  │  ├── Error analysis (error tree, heat map)              │  │
│  │  ├── Model explainability (SHAP global/local)           │  │
│  │  ├── Causal analysis (treatment effects)                │  │
│  │  └── Counterfactual explanations (what-if)              │  │
│  └─────────────────────────────────────────────────────────┘  │
│  → Dashboard viewable in AML Studio                            │
│  → Exportable as PDF governance report                         │
└────────────────────────────────────────────────────────────────┘
     │ artefacts stored in
     ▼
Storage Account ← Model + dataset + RAI artefacts
Key Vault       ← Workspace secrets
ACR             ← Custom model/component images
App Insights    ← Model monitoring telemetry
Log Analytics   ← Workspace audit logs
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | AML workspace audit logs and metrics |
| `azurerm_application_insights` | Model monitoring and experiment telemetry |
| `azurerm_key_vault` | Workspace secrets |
| `azurerm_storage_account` | Training data, model artefacts, RAI dashboard outputs |
| `azurerm_container_registry` | Custom component and model images |
| `azurerm_machine_learning_workspace` | AML workspace — hosts RAI dashboard |
| `azurerm_role_assignment` (×3) | AML MSI → Storage Contributor, KV Secrets Officer, AcrPull |
| `azurerm_monitor_diagnostic_setting` | Compute cluster events + run status → Log Analytics |

## Prerequisites

- Azure subscription with Contributor access
- Terraform ≥ 1.0
- Azure CLI with Bicep extension
- `Microsoft.MachineLearningServices` RP registered
- Python 3.8+ with `azure-ai-ml` SDK for running the RAI pipeline

## Usage

### Terraform

```bash
cd ai-ml/responsible-ai-dashboard/terraform
terraform init
terraform apply -var project_name=raidemo -var environment=dev
```

### Run the RAI Dashboard pipeline (Python SDK v2)

```python
from azure.ai.ml import MLClient, load_component
from azure.ai.ml.entities import AmlCompute
from azure.identity import DefaultAzureCredential

ml_client = MLClient(
    DefaultAzureCredential(),
    subscription_id="<sub>",
    resource_group_name="<rg>",
    workspace_name="<aml-workspace-name>"
)

# Register components from RAI component gallery
# https://github.com/Azure/RAI-vNext-Preview
from azure.ai.ml.components import RAIInsightsConstructComponent

# Build and submit pipeline
# (see full example in ARCHITECTURE.md)
```

## RAI Dashboard Components

| Component | What it produces | Key metrics |
|---|---|---|
| **Fairness** | Disparity between demographic groups | Demographic parity, equalized odds, equal opportunity |
| **Error Analysis** | Tree-based error segmentation | Error rate by feature slice, cohort comparison |
| **Explainability** | SHAP global + local feature importance | Top features, individual prediction explanations |
| **Causal Analysis** | Average treatment effects (ATE) | Policy effect estimation, individual treatment |
| **Counterfactuals** | What-if scenarios | Minimal feature changes to flip prediction |

## Customization

| Variable | Default | Description |
|---|---|---|
| `project_name` | *(required)* | Alphanumeric, max 12 chars |
| `environment` | `dev` | dev / staging / prod |
| `location` | `eastus` | Azure region |
| `log_retention_days` | `30` | Log Analytics retention |

## Operational Considerations

- **RAI dashboard is generated per model**: each model evaluation run generates one dashboard artefact stored in the AML workspace storage.
- **Compute**: RAI components require a compute cluster (CPU, min 4 vCPUs recommended). Provision via `azurerm_machine_learning_compute_cluster`.
- **Data sensitivity**: Training data used for RAI analysis may contain PII — tag storage with `DataClassification = Confidential` (already set).
- **Governance reports**: Export the RAI dashboard as PDF from AML Studio for audit/compliance documentation.
- **Scheduled re-evaluation**: Re-run the RAI pipeline after each model retraining to track fairness drift over time.

## Security Considerations

- AML workspace uses system-assigned MSI — no connection strings stored.
- Key Vault RBAC enabled; workspace MSI has `Key Vault Secrets Officer` (not Administrator).
- Storage allows no public blob access.
- Container Registry admin disabled.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.67 | $20.28 | $243.31 |
| Including example usage | $1.13 | $34.34 | $412.08 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- AML workspace itself: free (pay only for compute used)
- RAI pipeline run: compute cluster minutes (~30–60 min for medium datasets)
- Storage: minimal (< 1 GB for typical RAI artefacts)

## Next Steps

1. Provision a compute cluster: `azurerm_machine_learning_compute_cluster` with `min_node_count = 0`.
2. Register your trained model in the AML model registry.
3. Run the RAI dashboard pipeline using the Python SDK v2 or AML Studio UI.
4. Export and store the PDF governance report in a compliance document store.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-machinelearningservices-workspace 0.10.0](https://registry.terraform.io/modules/Azure/avm-res-machinelearningservices-workspace/azurerm/0.10.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/responsible-ai-dashboard/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/machine-learning-services/workspace 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/machine-learning-services/workspace/0.15.0/avm/res/machine-learning-services/workspace).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
