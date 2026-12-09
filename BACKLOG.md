# Azure Architecture backlog

Reviewed December 9, 2026. All 276 catalogued starter folders have Terraform and Bicep entry points. The [repository audit](catalog/repository-audit.md) records what passed locally and which plans still have limited coverage. [Completed backlog](_archive/BACKLOG_DONE.md)

## Architecture implementation worklist

The private inventory tracks 505 English Architecture Center pages. Of 207 concrete scenarios, 44 have a confirmed starter relationship in both languages. **163 scenarios remain**. For **118**, the review identified related code and named the missing capability. For **45**, it found no starter implementing the article’s workflow. [Full list of articles with no matching starter](catalog/architecture-center-coverage.md#articles-with-no-matching-starter) · [Existing starter comparisons](catalog/architecture-center-coverage.md#implementation-comparisons)

The December 9 review identified existing OpenShift platform code for Maximo. The [blue-green AKS starter](disaster-recovery/aks-cross-region/BLUE_GREEN.md) now includes a tested promotion and rollback workflow. Threat mapping is tracked as guidance, with a [worksheet for assessing an existing environment](security/threat-mapping.md).

## Azure checks saved for a target environment

| Workload | Inputs needed for live verification |
| --- | --- |
| WordPress | An AKS cluster with workload identity, the Key Vault CSI driver and a Trident-backed Azure NetApp Files StorageClass for the AKS variant. Private MySQL connectivity and first-boot access for either hosting option. [AKS](web/wordpress-aks/README.md) · [App Service](web/wordpress-app-service/README.md) |
| Grounded Word generation and model usage monitoring | A permitted Search corpus, a single-tenant API registration and a model deployment with regional quota to check generated briefs. Representative gateway traffic under two APIM subscriptions to verify token attribution in Log Analytics. [Word generation](ai-ml/azure-openai-chat-baseline/DOCUMENT_GENERATION.md) · [Usage monitoring](ai-ml/openai-apim-gateway/README.md) |
| IPv6, Redis and carbon measurements | A target VNet to verify dual-stack routing, a private Cosmos DB and Redis deployment to observe identity propagation and change-feed recovery, and measured workload energy and emissions data to check the carbon score against the source. [IPv6](networking/ipv6-dual-stack/README.md) · [Redis](database/event-driven-redis-cosmos/README.md) · [Carbon measurements](compute/functions-flex-consumption/examples/carbon-intensity/README.md) |
| Foundry chat and gateway | Identify a permitted Search index, test users, external app registration and candidate APIM subscription. Confirm regional model quota and a representative prompt set before a live comparison. [Hosted chat](ai-ml/basic-foundry-chat/README.md) · [External authentication](ai-ml/openai-apim-gateway/EXTERNAL_AUTH.md) |
| Fabric data access | Identify the producer group, authorized Fabric workspace, lakehouse and connection. For the NetApp variant, provide a populated NFS path, non-root file identity, trusted certificate and standard-mode gateway with private connectivity. [Federated storage](data/microsoft-fabric-analytics/README.md) · [NetApp object access](storage/azure-netapp-files/OBJECT_ACCESS.md) |
| MongoDB Atlas mirroring | Select the source collection, confirm change-stream post-images and retention, and identify the Fabric open mirror and the managed identity allowed to write its landing zone. [Mirror runbook](compute/azure-container-apps-jobs/examples/atlas-mirror/README.md) |
| Quantum jobs | Identify the approved subscription, IonQ offering and cost limit for a live test submission. The direct client also runs against the local QDK simulator. [Quantum starter](compute/quantum-classical-integration/README.md) |
| Cache-aside and blue-green AKS | Agree on allowed cache staleness and an outbox replay interval, and nominate the Entra API role and database admin group. For AKS, identify both private ingress addresses, trusted TLS certificate, DNS owner and application data rollback procedure. [Cache-aside](database/cache-aside-redis-postgresql/README.md) · [Blue-green AKS](disaster-recovery/aks-cross-region/BLUE_GREEN.md) |

## Decisions and dated rechecks

| Item | Work completed | What remains |
| --- | --- | --- |
| Regional Azure OpenAI replacement and March review | Checked availability in East US and East US 2. Tested both the compatibility model and Microsoft's named GPT-5.1 successor locally under the existing regional Standard configuration. | Recheck the live offers on March 29, 2027. A production switch requires subscription quota, a cost ceiling and representative inference results before the remaining applicable GPT-4o offers retire on April 14. [Model review and tests](ai-ml/MODEL_INVENTORY.md) |
| Azure Monitor | Updated classic Azure Red Hat OpenShift, DevTest Labs and Azure Lab Services to export only explicitly selected categories verified against the resource. Valid and rejected selections have local test coverage. | Before applying to an existing export, provide its current category selection. A live target is needed to confirm categories for a particular instance. [Diagnostic settings and adoption](catalog/diagnostic-category-review.md) |
| Source attribution | Reviewed the previous 60 missing origins using introducing commits and original assessments. Each now has a documented source or an explicit custom origin. | Twelve historical source records still lack evidence proving an exact replacement. Preserve the original links and documented alternatives until Microsoft or the original author establishes continuity. [Source evidence](catalog/starter-provenance-review.json) · [Historical sources](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| December Architecture Center review | Reviewed October–December and rechecked the nine December entries against the live changelog on December 9. Both English indexes still cover 505 pages. | Reconcile later additions and revisions at quarter close. [Quarterly review](catalog/quarterly-architecture-center-review.md) |

For a future change to the Windows Logic Apps Node setting, supply a representative Standard workflow that exercises inline JavaScript. Both configured hosts and the workflow-specific check are documented in the [Logic Apps Standard guide](integration/logic-apps-standard/README.md).
