---
name: AI model update needed
about: Flag a model retirement, version upgrade, or new model family adoption
title: "chore(ai-ml): update <model-name> in <pattern-slug>"
labels: ["model-update", "ai-ml"]
assignees: []
---

## Model details

| Field | Value |
|---|---|
| **Current model** | e.g. `gpt-4o 2024-11-20` |
| **Recommended replacement** | e.g. `gpt-4o 2025-04-14` |
| **Reason** | Retirement / new stable version / new model family |
| **Retirement date** | |
| **Source** | Link to Azure OpenAI deprecation notice or changelog |

## Affected patterns

<!-- List all patterns that reference the deprecated/outdated model. -->

- `ai-ml/`
- 

## Impact assessment

- [ ] API compatibility confirmed (same endpoint / same request format)
- [ ] Capacity / TPM limits verified for replacement model
- [ ] `azurerm_cognitive_deployment` resource `model.version` updated in each pattern
- [ ] `ai-ml/MODEL_INVENTORY.md` updated
- [ ] `MODEL_HISTORY.md` updated in each affected pattern (add Rev entry)

## Files to update

```
ai-ml/<pattern>/main.tf        # model.version = "..."
ai-ml/<pattern>/MODEL_HISTORY.md
ai-ml/MODEL_INVENTORY.md
```

## Checklist before closing

- [ ] All affected `main.tf` files updated and `terraform fmt` run
- [ ] `MODEL_INVENTORY.md` Rev C (or next revision) entry added
- [ ] `MODEL_HISTORY.md` updated in every changed pattern
- [ ] PR merged and verified by re-running `scripts/caf-scan.ps1`
