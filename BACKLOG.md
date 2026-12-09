# Azure Architecture backlog

Updated December 8, 2026. The [completed backlog](_archive/BACKLOG_DONE.md) preserves earlier work. The [repository audit](catalog/repository-audit.md) records local verification and its limits.

## Inputs to discuss

| Item | Input needed to continue | Where the evidence is saved |
| --- | --- | --- |
| Azure OpenAI models | Choose the allowed processing region and deployment SKU, confirm quota and budget, and provide representative prompts or retrieval cases. These determine whether a successor can replace the regional GPT-4o defaults before the remaining offerings retire on April 14, 2027. | [Model candidates, dates and migration tests](ai-ml/MODEL_INVENTORY.md) |
| Azure Monitor categories | Provide read-only category output or access to an existing classic Azure Red Hat OpenShift cluster, DevTest Lab and Azure Lab Services lab. The table gives the exact command and fields to capture. | [Three open resource types](catalog/diagnostic-category-review.md) |
| External provenance | Supply original citations, earlier source exports or attributable design records for any of the 60 unverified origins or 12 historical URLs returning 404. Each row has its local evidence or candidate link. | [Starter provenance](catalog/starter-provenance-review.json) and [historical sources](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |

If you need to change the Windows Logic Apps Node host setting, supply a representative Standard workflow that exercises its inline JavaScript actions. Both starter hosts now use the documented deployed worker. Their current host setting and the workflow-specific compatibility check are recorded in the [Logic Apps Standard guide](integration/logic-apps-standard/README.md).

## Architecture implementation worklist

The catalog tracks all 505 English pages in the two official indexes. Of the 208 architecture scenarios, 28 have a confirmed starter relationship. The other 180 have individual records. For 123 there is related code that misses part of the architecture. For 57 the review found no matching starter. Those counts describe the remaining implementation work after testing the existing repo. Use the stable article IDs to select future implementation batches. [Article-by-article worklist](catalog/architecture-center-coverage.md) · [Comparison with existing starters](catalog/architecture-scenario-reviews.json)

The Foundry chat baseline also has a language-specific gap. Terraform provisions the workload. Its Bicep entry creates the resource group and can be extended once the deployment configuration is selected. Five other catalog folders have a missing language entry listed in the coverage table. [Chat Bicep scope](ai-ml/azure-openai-chat-baseline/bicep/README.md) · [Missing entry files](catalog/architecture-center-coverage.md#missing-catalogued-entry-files)

## Dated follow-ups

- At the end of December 2026, review changelog entries published after December 8 and reconcile the quarter. Repeat at each quarter close. [Quarterly review procedure](catalog/quarterly-architecture-center-review.md)
- On March 29, 2027, recheck model retirement dates, regional availability and results from the replacement workload tests. [Model review](ai-ml/MODEL_INVENTORY.md)

Starter-specific deployment prerequisites, adoption of existing Terraform state, billable cutovers and regional checks are recorded in the affected starter READMEs. [Validation log](STARTER_REFRESH_LOG.md)
