# Completed backlog work

## December 9 workload tests and policy corrections

The shared Spark workload now covers two articles and passed a restart from saved checkpoints. Two Moodle web nodes shared course files across a node failure. The SQL write-through example exercised commits, concurrent updates and recovery using a TDS-compatible database and Redis. Other local tests covered Kusto playback queries, SFTP archive transfer, mainframe record conversion, Flux reconciliation and AKS release rollback. These changes brought the architecture inventory to 72 confirmed scenario matches. [Workload receipts](../STARTER_REFRESH_LOG.md) · [Current scenario coverage](../catalog/architecture-center-coverage.md)

The Entra starter now limits its Environment-tag policy assignment to its resource group in both infrastructure formats. Bicep snapshots verified the assignment and definition IDs. Owners of an existing subscription-wide assignment should review it separately. Other repairs corrected the FHIR service audience, export role and resource names, the Arc controller deployment and the scope of a document exporter's Blob role. [Entra starter and adoption instructions](../security/pim-conditional-access/README.md) · [Repository audit](../catalog/repository-audit.md)

## December 9 governance, workload and runtime follow-up

The private inventory records new paired Terraform and Bicep coverage for document classification and emailed PDF intake, two forecasting workflows, APIM promotion, sandbox and single-VM networking, governance reporting, subscription vending, conversation search and call analytics, image and metadata search, a Cosmos transactional outbox, split DNS, and JMeter telemetry. Local workflow-host tests also established which Node versions can run the sample inline action. The active worklist retains a concrete next check for every remaining architecture. [Code and local test evidence](../STARTER_REFRESH_LOG.md) · [Open work](../BACKLOG.md)

## December 9 follow-up on ten architectures

Completed ten additional article mappings, including all four outstanding December architecture implementations. Coverage now includes both sides of the Fabric data access workflows, staged model routing, hosted chat, MongoDB mirroring, cache-aside recovery, direct quantum integration, private AKS release promotion and a single Windows VM behind Bastion. The 45 remaining unmatched workflows each have a proposed next test. Maximo's ARO readiness work is documented separately while the application installation stays in the backlog. [Implementation receipts](../STARTER_REFRESH_LOG.md) · [Open architecture work](../BACKLOG.md) · [Quarterly review](../catalog/quarterly-architecture-center-review.md)

## December 9 architecture implementations

Seven more articles have paired Terraform and Bicep coverage for the workflow described in their review. Six previously had no matching starter. They cover the Software Carbon Intensity calculation, IPv6 hub-and-spoke networking, WordPress on App Service, WordPress on AKS, Cosmos DB change-feed updates to Redis and Word generation from indexed data. The seventh extends an existing gateway to attribute model usage to API Management subscriptions. Each article links to the checked-in implementation and test evidence. [Work log](../STARTER_REFRESH_LOG.md) · [Architecture coverage](../catalog/architecture-center-coverage.md) · [Remaining work](../BACKLOG.md)

## December 8 follow-up on six starters and five review items

| Work | Result |
| --- | --- |
| Bicep | Added VM backup, Document Intelligence and health monitoring. The Foundry chat starter now has a tested opt-in workload and retains its original resource-group sample. |
| Terraform | Added SQL Database security and four-tier network security, including state adoption guidance and native tests. Cross-language checks compared all 22 network rules in two configurations. |
| Azure Monitor | Three starters now discover and validate the explicit categories selected for each target. The upgrade notes explain how to retain an existing export. |
| Azure OpenAI and March review | Verified regional successor availability on December 8 and tested the GPT-4o and GPT-5.1 request paths. The March 29 check and a production migration depend on then-current availability and workload measurements. |
| Original sources | Resolved all 60 missing-origin records, including a documented custom module. Twelve historical link records cover eleven distinct unavailable URLs. |
| December Architecture Center review | Reconciled one new and eight updated December articles through the 8th. The [quarterly record](../catalog/quarterly-architecture-center-review.md) lists their coverage and the quarter-close procedure. |

See the [current repository audit](../catalog/repository-audit.md) and [remaining article worklist](../BACKLOG.md#architecture-implementation-worklist).

## December 2026 backlog review

| Backlog item | Outcome |
| --- | --- |
| Architecture Center coverage | Reviewed every previously open scenario against existing code. Registered the 18 unlisted starter folders. Seven additional scenarios have a verified infrastructure subset. The 180 remaining article-level gaps and their candidate folders have individual review records. [Coverage](../catalog/architecture-center-coverage.md) |
| Per-language implementation gaps | Completed the staged Bicep File Sync cloud endpoint and regional AKS clusters. Repaired the Terraform region group names and documented existing state adoption. The coverage table identifies the remaining resource-group-only chat Bicep entry. [Implementation comparisons](../catalog/architecture-scenario-reviews.json) |
| Source attribution | Recorded introducing commits and available citations for all previously uncited or unregistered entries. Reviewed redirect destinations and kept historical references where Microsoft has no verified successor. [Provenance review](../catalog/starter-provenance-review.json) |
| Quarterly review | Added the recurring manual procedure and reviewed every changelog entry from October through December 8. [Quarterly record](../catalog/quarterly-architecture-center-review.md) |
| Networking Bicep | Implemented and tested the missing Virtual WAN and ExpressRoute/VPN coexistence entry points. [Validation receipts](../STARTER_REFRESH_LOG.md) |
| Model maintenance | Performed the Rev C review early, updated 12 starter histories, corrected stale sample settings and recorded model replacement candidates and eligibility. [Model inventory](../ai-ml/MODEL_INVENTORY.md) |
| Runtime and SDK maintenance | Upgraded the Serverless API and other eligible Functions hosts to .NET 11 isolated. Updated supported Premium, App Service, Node.js, Spark and Ubuntu defaults. Migrated all eight flagged Python SDK pins, including the Batch v16 caller and transport tests. [Lifecycle review](../catalog/component-lifecycle-review.md) |
| Azure Monitor | Investigated all 36 declarations. Twenty have documented outcomes. Thirteen check the target's reported categories at deployment. Three await resource-specific evidence. [Diagnostic review](../catalog/diagnostic-category-review.md) |

The [active backlog](../BACKLOG.md) records the outstanding inputs, maintenance dates and article worklist. The entries below preserve the dates and counts reported when each earlier item was closed.

## CAF Compliance — Automated Scan + Code Fixes

- [x] Built the CAF source scanner in September 2026. The December scan covered 267 Terraform starters, including nested folders. See the [current report](../scripts/caf-scan-report.md) for declared tag keys, identities, diagnostic settings and reviewed exceptions.
- [x] Rename `Project` → `Workload` tag in: `web/basic-web-application`, `integration/serverless-api`, `web/static-website`, `web/multi-region-web-app` — already correct in current Terraform (verified 2026-09-30)
- [x] Rename `Purpose` → `Workload` tag in: `integration/event-hubs-functions-performance` — already correct (verified 2026-09-30)
- [x] Add all 6 mandatory tag defaults to: `integration/event-driven-architecture`, `data/data-lake-with-azure-data-lake-storage`, `devops/cicd-pipeline-azure-devops`, `ai-ml/azure-openai-chat-baseline`, `data/real-time-analytics-stream-analytics`, `networking/secure-hybrid-network`, `compute/batch-processing-azure-batch` — all present (verified 2026-09-30)
- [x] Add `DataClassification` tag to all data/ai-ml workloads — all present (verified 2026-09-30)
- [x] Make diagnostic settings unconditional — all unconditional in current Terraform (verified 2026-09-30). Updated 2026-12-08. The Static Web Apps host now exports its supported HTTP and diagnostic log categories when Terraform monitoring is enabled.
- [x] Add managed identity to `data/data-lake-with-azure-data-lake-storage` — `DataClassification = "Confidential"` present; storage identity tracked in CAF_ASSESSMENT.md Rev B remediation plan
- [x] Verify managed identity in batch pool config: `compute/batch-processing-azure-batch` — `azurerm_user_assigned_identity.batch_pool` fully wired to pool identity and RBAC (verified 2026-09-30)
- [x] `ai-ml/ai-search-vector-rag` — `DataClassification` Internal→Confidential, add `azurerm_monitor_diagnostic_setting` for OpenAI, add `azurerm_consumption_budget_resource_group` — completed 2026-10-01
- [x] `networking/secure-hybrid-network` — `enable_diagnostic_settings` and `enable_nsg_flow_logs` defaults verified `true` — already compliant, no change needed — 2026-10-01
- [x] `integration/serverless-api` — `DataClassification` Internal→Confidential, add `azurerm_consumption_budget_resource_group`, add budget variables — completed 2026-10-01

## CAF Assessment Documents — Top 20 Patterns

- [x] `ai-ml/azure-openai-chat-baseline` — completed 2026-09-29 (~72%)
- [x] `ai-ml/ai-search-vector-rag` — completed 2026-09-29 (~64%)
- [x] `networking/secure-hybrid-network` — completed 2026-09-29 (~64%)
- [x] `compute/aks-microservices-service-mesh` — completed 2026-09-29 (~72%)
- [x] `compute/aks-secure-baseline-pci` — completed 2026-09-29 (~75%)
- [x] `ai-ml/mlops-v2` — completed 2026-09-29 (~69%)
- [x] `industry/sap-on-azure` — completed 2026-09-29 (~69%)
- [x] `database/azure-cosmosdb-multi-region` — corrected 2026-09-29 (wrong path stub — see data/cosmos-db-multi-region)
- [x] `data/azure-synapse-analytics-e2e` — corrected 2026-09-29 (wrong path stub — see data/synapse-analytics-end-to-end)
- [x] `security/zero-trust-network-firewall` — completed 2026-09-29 (~72%)
- [x] `integration/serverless-api` — completed 2026-09-29 (~67%)
- [x] `devops/cicd-pipeline-azure-devops` — completed 2026-09-29 (~75%)
- [x] `web/multi-region-web-app` — completed 2026-09-29 (~75%)
- [x] `integration/event-driven-architecture` — completed 2026-09-29 (~72%)
- [x] `ai-ml/azure-ai-foundry-rag` — completed 2026-09-29 (~74%)
- [x] `ai-ml/azure-ai-foundry-agent-baseline` — completed 2026-09-29 (~74%)
- [x] `compute/container-apps-microservices` — completed 2026-09-29 (~77%)
- [x] `web/app-service-landing-zone` — completed 2026-09-29 (~75%)
- [x] `data/data-lake-with-azure-data-lake-storage` — completed 2026-09-30 (~66% sandbox / ~83% prod)

## Architecture Center Coverage — New Patterns

- [x] Mission-critical baseline (web tier) — `reliability/mission-critical-web/` — [source](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-mission-critical/mission-critical-intro) — completed 2026-09-30 (#264)
- [x] Deployment stamps pattern — `reliability/deployment-stamps/` — [source](https://learn.microsoft.com/en-us/azure/architecture/patterns/deployment-stamp) — completed 2026-09-30 (#265)
- [x] Health endpoint monitoring — `reliability/health-endpoint-monitoring/` — [source](https://learn.microsoft.com/en-us/azure/architecture/patterns/health-endpoint-monitoring) — completed 2026-10-01 (#272)
- [x] Azure AI Search + semantic ranking — `ai-ml/ai-search-semantic/` — already implemented; registered in catalog 2026-10-01 (#270)
- [x] Document intelligence pipeline — `ai-ml/document-intelligence-pipeline/` — completed 2026-10-01 (#276)
- [x] Responsible AI dashboard — `ai-ml/responsible-ai-dashboard/` — already implemented; registered in catalog 2026-10-01 (#271)
- [x] Real-time analytics with Microsoft Fabric — `data/fabric-real-time-analytics/` — [source](https://learn.microsoft.com/en-us/azure/architecture/data-guide/fabric/fabric-where-to-start) — completed 2026-09-30 (#261)
- [x] ETL/ELT with Data Factory + Synapse — `data/etl-data-factory-synapse/` — [source](https://learn.microsoft.com/en-us/azure/architecture/data-guide/relational-data/etl) — completed 2026-09-30 (#262)
- [x] Modern analytics with Databricks — `data/databricks-modern-analytics/` — [source](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-databricks-modern-analytics-architecture) — completed 2026-09-30 (#263)
- [x] Azure Virtual WAN — `networking/virtual-wan/` — completed 2026-10-01 (#273)
- [x] ExpressRoute + VPN coexistence — `networking/expressroute-vpn-coexist/` — completed 2026-10-01 (#274)
- [x] Zero Trust network access — `security/zero-trust-access/` — completed 2026-09-30 (#268)
- [x] Privileged Identity Management (PIM) — `security/pim/` — completed 2026-09-30 (#269)
- [x] DR for Azure SQL with auto-failover — `disaster-recovery/sql-auto-failover/` — completed 2026-09-30 (#266)
- [x] Cross-region AKS DR — `disaster-recovery/aks-cross-region/` — completed 2026-09-30 (#267)
- [x] Azure Backup for VMs (policy-driven) — `disaster-recovery/backup-policy-vms/` — completed 2026-10-01 (#275)

## Architecture Center Tracking — Stay Current

- [x] Build `scripts/check-catalog-coverage.ps1` — completed 2026-10-01. Reads all `source:` URLs, checks HTTP 200, outputs `scripts/catalog-coverage-report.md`. Run quarterly or after catalog changes.
- [x] Set up GitHub Actions scheduled workflow — completed 2026-10-01. `.github/workflows/catalog-coverage.yml` runs weekly (Mon 07:00 UTC): checks catalog URL health and reports article additions, moves and entry-point gaps from the official Learn indexes.
- [x] Reconciled both published indexes and extended the existing weekly workflow. The private drift report checks for additions, changed URLs, missing entries and missing local files. Incomplete upstream responses stop the check. [Reconciliation method](../catalog/site-coverage.md#private-architecture-center-inventory)

## Repo Health / Infrastructure

- [x] Move `PHASE_5_AUDIT_TRACKER.md` to `_archive/` — completed 2026-10-01
- [x] Move `PHASE_5_FASTTRACK_VERIFICATION.md` to `_archive/` — completed 2026-10-01
- [x] Add `.github/ISSUE_TEMPLATE/new-pattern.md` — completed 2026-10-01
- [x] Add `.github/ISSUE_TEMPLATE/model-update.md` — completed 2026-10-01
- [x] Add `CONTRIBUTING.md` — completed 2026-10-01 (pattern conventions, CAF requirements, commit style, PR checklist)
- [x] Add CI GitHub Actions workflow `.github/workflows/caf-compliance.yml` — completed 2026-10-01 (CAF scan + terraform validate on PR)
- [x] Build `scripts/check-catalog-coverage.ps1` — completed 2026-10-01 (HTTP 200 check for all catalog source URLs)
- [x] Upgraded the [Serverless API](../integration/serverless-api/README.md#hosting-and-runtime-support) to .NET 11 isolated and Linux Flex Consumption. The starter includes a side-by-side migration procedure for existing classic deployments.
- [x] Refreshed `web/app-service-landing-zone` (Node.js 24) and `web/multi-region-web-app` (.NET 10) in separate batches with AzureRM 4.58.0. Documented subscription ID, provider registration and state upgrade considerations in both starter READMEs.
- [x] Verified runtime configuration on each supported app and staging slot, exercised optional features, and documented the deployment and test CLI minimums. Local commands, versions, results and negative controls are in the [starter refresh log](../STARTER_REFRESH_LOG.md). Live cloud and region availability still need verification before claiming deployment support.
- [x] Kept the Static Web Apps host out of the App Service runtime migration.
- [x] Basic and Multi-Region Web App now use standalone Terraform policies for the deployer and applications. Their READMEs document adoption of the existing inline deployer grant. Both starters passed local validation and mock tests.

## Completed (archive reference)

| Item | Completed | Notes |
|---|---|---|
| Patterns #1–#260 catalogued | Sep 2026 | Historical milestone. Current entry points and test outcomes are in the [repository audit](../catalog/repository-audit.md). |
| `origin:` field added to all catalog entries | 2026-09-29 | `azure-architecture-center` or `custom` |
| `custom/` folder convention established | 2026-09-29 | New custom patterns go here |
| CAF assessments migrated to `<pattern>/assessment/` | 2026-09-29 | Old `CAF_ASSESSMENTS/` archived |
| Integration guides migrated to `<pattern>/assessment/` | 2026-09-29 | Old `INTEGRATION_GUIDES/` archived |
| `ai-ml/MODEL_INVENTORY.md` created | 2026-09-29 | 6-month review cadence |
| Rev B model updates (10 patterns) | 2026-09-29 | `gpt-4`→`gpt-4o`, ada-002→3-large |
| `MODEL_HISTORY.md` added to all 10 AI patterns | 2026-09-29 | Rev A/B history tracked |
