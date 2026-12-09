# Azure Architecture backlog

Reviewed December 9, 2026. All 272 catalogued starter folders have Terraform and Bicep entry points. The [repository audit](catalog/repository-audit.md) records what passed locally and which plans still have limited coverage. [Completed backlog](_archive/BACKLOG_DONE.md)

## Architecture implementation worklist

The private inventory tracks 505 English Architecture Center pages. Of 208 concrete scenarios, 32 have a confirmed starter relationship in both languages. **176 scenarios remain**. For **123**, the review identified related code and named the missing capability. For **53**, it found no starter implementing the article’s workflow. [Full list of articles with no matching starter](catalog/architecture-center-coverage.md#articles-with-no-matching-starter) · [Existing starter comparisons](catalog/architecture-center-coverage.md#implementation-comparisons)

## Decisions and dated rechecks

| Item | Completed December 8 | What remains |
| --- | --- | --- |
| Regional Azure OpenAI replacement and March review | Checked availability in East US and East US 2. Tested both the compatibility model and Microsoft's named GPT-5.1 successor locally under the existing regional Standard configuration. | Recheck the live offers on March 29, 2027. A production switch requires subscription quota, a cost ceiling and representative inference results before the remaining applicable GPT-4o offers retire on April 14. [Model review and tests](ai-ml/MODEL_INVENTORY.md) |
| Azure Monitor | Updated classic Azure Red Hat OpenShift, DevTest Labs and Azure Lab Services to export only explicitly selected categories verified against the resource. Valid and rejected selections have local test coverage. | Before applying to an existing export, provide its current category selection. A live target is needed to confirm categories for a particular instance. [Diagnostic settings and adoption](catalog/diagnostic-category-review.md) |
| Source attribution | Reviewed the previous 60 missing origins using introducing commits and original assessments. Each now has a documented source or an explicit custom origin. | Twelve historical source records still lack evidence proving an exact replacement. Preserve the original links and documented alternatives until Microsoft or the original author establishes continuity. [Source evidence](catalog/starter-provenance-review.json) · [Historical sources](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| December Architecture Center review | Reviewed the October–December changelog through December 8 and reconciled it with both English indexes. | Check articles published December 9–31 at quarter close. [Quarterly review](catalog/quarterly-architecture-center-review.md) |

For a future change to the Windows Logic Apps Node setting, supply a representative Standard workflow that exercises inline JavaScript. Both configured hosts and the workflow-specific check are documented in the [Logic Apps Standard guide](integration/logic-apps-standard/README.md).
