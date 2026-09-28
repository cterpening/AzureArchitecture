# Architecture Notes: Azure Responsible AI Governance Dashboard

## Design Decisions

### AML Workspace as RAI Host

The RAI dashboard is a first-party AML feature available through the `raiwidgets` Python library and AML pipeline components. It requires an AML workspace — there is no standalone RAI dashboard service. The workspace provisioned here serves as the governance hub for all model fairness and explainability artefacts.

### RAI Pipeline Architecture

```
AML Pipeline Job
  ├── Step 1: RAIInsightsConstructor
  │     inputs: model, train_data, test_data, target_column, task_type
  │     output: rai_insights_dashboard (mounted artefact)
  │
  ├── Step 2: AddFairness (optional)
  │     inputs: rai_insights_dashboard, sensitive_features
  │
  ├── Step 3: AddErrorAnalysis
  │     inputs: rai_insights_dashboard
  │
  ├── Step 4: AddExplanation
  │     inputs: rai_insights_dashboard
  │
  ├── Step 5: AddCausalAnalysis (optional)
  │     inputs: rai_insights_dashboard, treatment_features
  │
  ├── Step 6: AddCounterfactuals (optional)
  │     inputs: rai_insights_dashboard
  │
  └── Step 7: RAIInsightsGather
        inputs: all dashboard components
        output: gathered_rai_insights (viewable in Studio)
```

### Full Python Pipeline Example

```python
from azure.ai.ml import MLClient, Input, Output
from azure.ai.ml.dsl import pipeline
from azure.ai.ml.entities import AmlCompute
from azure.identity import DefaultAzureCredential

ml_client = MLClient(
    DefaultAzureCredential(),
    subscription_id="<sub>",
    resource_group_name="rg-raidemo-dev-<suffix>",
    workspace_name="aml-raidemo-dev-<suffix>"
)

# Ensure compute exists
ml_client.compute.begin_create_or_update(
    AmlCompute(name="rai-cluster", size="Standard_D4s_v3",
               min_instances=0, max_instances=4)
).result()

# Load components from registry
rai_constructor = ml_client.components.get("RAI_Insights_Constructor", version="0.15.0")
rai_explanation = ml_client.components.get("RAI_Add_Explanation_To_Dashboard", version="0.15.0")
rai_gather      = ml_client.components.get("RAI_Gather_Dashboard_Components", version="0.15.0")

@pipeline()
def rai_pipeline(model_input, train_data, test_data):
    construct = rai_constructor(
        model_input=model_input,
        train_dataset=train_data,
        test_dataset=test_data,
        target_column_name="income",
        task_type="classification",
    )
    explain = rai_explanation(
        rai_insights_dashboard=construct.outputs.rai_insights_dashboard,
    )
    return rai_gather(
        constructor_insights=construct.outputs.rai_insights_dashboard,
        insight_0=explain.outputs.explanation,
    ).outputs

pipeline_job = rai_pipeline(
    model_input=Input(type="mlflow_model", path="azureml:<model>@latest"),
    train_data=Input(type="mltable", path="azureml:<train-data>@latest"),
    test_data=Input(type="mltable",  path="azureml:<test-data>@latest"),
)
pipeline_job.compute = "rai-cluster"
ml_client.jobs.create_or_update(pipeline_job)
```

### Fairness Metrics Guide

| Metric | Definition | When to use |
|---|---|---|
| Demographic parity difference | P(ŷ=1\|A=0) - P(ŷ=1\|A=1) | Hiring, credit decisions |
| Equalized odds difference | Max of TPR and FPR differences across groups | Medical diagnosis |
| Equal opportunity difference | TPR(A=0) - TPR(A=1) | Loan approval, recidivism |

### Model Explainability

SHAP (SHapley Additive exPlanations) is the default explainability method. For large models (e.g., gradient boosted trees with 100k+ samples):
- Use `approximate=True` for faster computation
- Limit `max_train_size` to 5,000 rows for background dataset
- Use `mimic_explainer` for black-box models

### Governance Report Export

AML Studio → Model → RAI Dashboard → Export PDF. The PDF includes:
- Model metadata (name, version, task type)
- Dataset statistics
- All enabled RAI component outputs
- Timestamps and run IDs for audit trail

## Security Hardening Checklist

- [ ] Enable AML workspace managed VNet (`managed_network.isolation_mode = "AllowOnlyApprovedOutbound"`)
- [ ] Store training datasets in private ADLS Gen2 with private endpoint
- [ ] Enable data asset lineage tracking in Microsoft Purview
- [ ] Restrict compute cluster to specific subnet
- [ ] Enable AML workspace encryption with CMK

## References

- [RAI dashboard GitHub components](https://github.com/Azure/RAI-vNext-Preview)
- [Responsible AI toolbox](https://responsibleaitoolbox.ai/)
- [Fairlearn (open source)](https://fairlearn.org/)
- [SHAP library](https://shap.readthedocs.io/)
- [Microsoft AI fairness checklist](https://www.microsoft.com/en-us/research/publication/ai-fairness-checklist/)
