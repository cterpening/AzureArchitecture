---
name: Review an Azure AI model
about: Record a quarterly lifecycle review or evaluate a suggested replacement for a starter
title: "Review <model and version> in <starter>"
labels: ["model-update", "ai-ml"]
assignees: []
---

## Model lifecycle

Review each model quarterly. Start evaluating a successor once a model has six months or less before its published retirement. Record the exact model version, deployment type, and Azure region because availability varies by offering. [Microsoft retirement schedule](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule) · [Regional availability](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure-region-availability)

| Field | Value |
|---|---|
| Current model and version | |
| Current model retirement date and source | |
| Deployment type and Azure region | |
| Suggested replacement and version | |
| Suggested replacement retirement date and source | |
| Next review date | |

## Affected starters

<!-- Link the starter READMEs. Identify which configurations select the model by default and which retain it as an explicit option. -->

## Decision and evidence

- Record the decision to retain the current model, test a candidate, or change the suggested default.
- For a candidate, check supported request parameters and input types. Record regional quota, cost, and results on representative requests when a live comparison is available.
- For a default change, exercise the suggested and previous model versions in Terraform and Bicep, including available AVM variants. Verify the application deployment alias and document how existing users can retain their current model.
- Record the review and next checkpoint in `ai-ml/MODEL_INVENTORY.md`. Add a dated entry to each affected starter’s `MODEL_HISTORY.md` when its rollout guidance or configuration changes.
