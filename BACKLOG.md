# AzureSandbox Backlog

This is the single source of truth for all planned work. Items are ordered by priority within each section. Move items to `_archive/BACKLOG_DONE.md` when complete rather than deleting them.

**Last updated:** 2026-12-08. Current local test results and remaining limits are in the [repository audit](catalog/repository-audit.md).

---

## 1. CAF Compliance — Automated Scan + Code Fixes

> Source: PHASE_5_AUDIT_TRACKER.md (14 patterns manually audited May 2026) + conversation 2026-09-29

### 1a. Automated compliance scan script
- [x] Built the CAF source scanner in September 2026. The December scan covered 267 Terraform starters, including nested folders. See the [current report](scripts/caf-scan-report.md) for declared tag keys, identities, diagnostic settings and reviewed exceptions.

### 1b. Known tag gaps (from Phase 5 audit)
- [x] Rename `Project` → `Workload` tag in: `web/basic-web-application`, `integration/serverless-api`, `web/static-website`, `web/multi-region-web-app` — already correct in current Terraform (verified 2026-09-30)
- [x] Rename `Purpose` → `Workload` tag in: `integration/event-hubs-functions-performance` — already correct (verified 2026-09-30)
- [x] Add all 6 mandatory tag defaults to: `integration/event-driven-architecture`, `data/data-lake-with-azure-data-lake-storage`, `devops/cicd-pipeline-azure-devops`, `ai-ml/azure-openai-chat-baseline`, `data/real-time-analytics-stream-analytics`, `networking/secure-hybrid-network`, `compute/batch-processing-azure-batch` — all present (verified 2026-09-30)
- [x] Add `DataClassification` tag to all data/ai-ml workloads — all present (verified 2026-09-30)

### 1c. Known diagnostic settings gaps
- [x] Make diagnostic settings unconditional — all unconditional in current Terraform (verified 2026-09-30). Updated 2026-12-08. The Static Web Apps host now exports its supported HTTP and diagnostic log categories when Terraform monitoring is enabled.

### 1d. Known managed identity gaps
- [x] Add managed identity to `data/data-lake-with-azure-data-lake-storage` — `DataClassification = "Confidential"` present; storage identity tracked in CAF_ASSESSMENT.md Rev B remediation plan
- [x] Verify managed identity in batch pool config: `compute/batch-processing-azure-batch` — `azurerm_user_assigned_identity.batch_pool` fully wired to pool identity and RBAC (verified 2026-09-30)

### 1e. Terraform fixes for low-scoring patterns (from CAF scan)
- [x] `ai-ml/ai-search-vector-rag` — `DataClassification` Internal→Confidential, add `azurerm_monitor_diagnostic_setting` for OpenAI, add `azurerm_consumption_budget_resource_group` — completed 2026-10-01
- [x] `networking/secure-hybrid-network` — `enable_diagnostic_settings` and `enable_nsg_flow_logs` defaults verified `true` — already compliant, no change needed — 2026-10-01
- [x] `integration/serverless-api` — `DataClassification` Internal→Confidential, add `azurerm_consumption_budget_resource_group`, add budget variables — completed 2026-10-01

---

## 2. CAF Assessment Documents — Top 20 Patterns

> Full 5-pillar CAF_ASSESSMENT.md for the most-used, site-sourced patterns.
> Template: `_template/assessment/CAF_ASSESSMENT.md`
> 10 patterns already have assessments (migrated from old CAF_ASSESSMENTS/ folder).

Patterns still needing assessment (prioritised by likely usage):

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

---

## 3. Architecture Center Coverage — New Patterns

> The reconciled English inventory contains 505 pages. Of 208 architecture or implementation scenarios, 21 have a confirmed starter mapping and 187 await confirmation or implementation. See the [complete coverage table](catalog/architecture-center-coverage.md).
> New patterns go in `<category>/<slug>/` with source URL pointing to the article.

### High-value gaps identified (not yet implemented)

**Reliability / Mission-Critical**
- [x] Mission-critical baseline (web tier) — `reliability/mission-critical-web/` — [source](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-mission-critical/mission-critical-intro) — completed 2026-09-30 (#264)
- [x] Deployment stamps pattern — `reliability/deployment-stamps/` — [source](https://learn.microsoft.com/en-us/azure/architecture/patterns/deployment-stamp) — completed 2026-09-30 (#265)
- [x] Health endpoint monitoring — `reliability/health-endpoint-monitoring/` — [source](https://learn.microsoft.com/en-us/azure/architecture/patterns/health-endpoint-monitoring) — completed 2026-10-01 (#272)

**AI / ML**
- [x] Azure AI Search + semantic ranking — `ai-ml/ai-search-semantic/` — already implemented; registered in catalog 2026-10-01 (#270)
- [x] Document intelligence pipeline — `ai-ml/document-intelligence-pipeline/` — completed 2026-10-01 (#276)
- [x] Responsible AI dashboard — `ai-ml/responsible-ai-dashboard/` — already implemented; registered in catalog 2026-10-01 (#271)

**Data**
- [x] Real-time analytics with Microsoft Fabric — `data/fabric-real-time-analytics/` — [source](https://learn.microsoft.com/en-us/azure/architecture/data-guide/fabric/fabric-where-to-start) — completed 2026-09-30 (#261)
- [x] ETL/ELT with Data Factory + Synapse — `data/etl-data-factory-synapse/` — [source](https://learn.microsoft.com/en-us/azure/architecture/data-guide/relational-data/etl) — completed 2026-09-30 (#262)
- [x] Modern analytics with Databricks — `data/databricks-modern-analytics/` — [source](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-databricks-modern-analytics-architecture) — completed 2026-09-30 (#263)

**Networking**
- [x] Azure Virtual WAN — `networking/virtual-wan/` — completed 2026-10-01 (#273)
- [x] ExpressRoute + VPN coexistence — `networking/expressroute-vpn-coexist/` — completed 2026-10-01 (#274)

**Security**
- [x] Zero Trust network access — `security/zero-trust-access/` — completed 2026-09-30 (#268)
- [x] Privileged Identity Management (PIM) — `security/pim/` — completed 2026-09-30 (#269)

**Disaster Recovery**
- [x] DR for Azure SQL with auto-failover — `disaster-recovery/sql-auto-failover/` — completed 2026-09-30 (#266)
- [x] Cross-region AKS DR — `disaster-recovery/aks-cross-region/` — completed 2026-09-30 (#267)
- [x] Azure Backup for VMs (policy-driven) — `disaster-recovery/backup-policy-vms/` — completed 2026-10-01 (#275)

### Process for adding new patterns
1. Check [Architecture Center changelog](https://learn.microsoft.com/en-us/azure/architecture/changelog) for new articles
2. Add pattern following folder convention in `CONTINUATION_PROMPT.md`
3. Set `origin: azure-architecture-center` and link the specific article URL

---

## 4. Architecture Center Tracking — Stay Current

> Mechanism to detect new/updated Architecture Center articles.

- [x] Build `scripts/check-catalog-coverage.ps1` — completed 2026-10-01. Reads all `source:` URLs, checks HTTP 200, outputs `scripts/catalog-coverage-report.md`. Run quarterly or after catalog changes.
- [x] Set up GitHub Actions scheduled workflow — completed 2026-10-01. `.github/workflows/catalog-coverage.yml` runs weekly (Mon 07:00 UTC): checks catalog URL health and reports article additions, moves and entry-point gaps from the official Learn indexes.
- [ ] Add quarterly manual step: review [Architecture Center changelog](https://learn.microsoft.com/en-us/azure/architecture/changelog), add new articles to backlog section 3 above


### Architecture Center catalog reconciliation

- [x] Reconciled both published indexes and extended the existing weekly workflow. The private drift report checks for additions, changed URLs, missing entries and missing local files. Incomplete upstream responses stop the check. [Reconciliation method](catalog/site-coverage.md#private-architecture-center-inventory)
- [ ] Review the 187 open scenario mappings against existing implementations before creating new starters. Resolve the two missing Bicep entries among the 21 mapped scenarios and assign catalog IDs to the 18 unregistered folders. [Coverage table](catalog/architecture-center-coverage.md)
- [ ] Resolve the eight source URLs that returned HTTP 404 and recover provenance for catalog IDs missing a citation. Review ambiguous redirects against the current article before marking a match. [Catalog evidence](catalog/architecture-center-inventory.json)

---

## 5. AI Model Maintenance

> Already in place. Tracked in `ai-ml/MODEL_INVENTORY.md`.

- [ ] **Rev C review due: 2027-03-29**
  - Check `gpt-4o 2024-11-20` for newer stable version
  - Check `gpt-4o-mini 2024-07-18` for newer stable version
  - Check `text-embedding-3-large v1` for superseding version
  - Check for new model families (o3, o4, etc.) worth adopting
  - Update `MODEL_INVENTORY.md` and all affected `MODEL_HISTORY.md` files

---

## 6. Repo Health / Infrastructure

- [x] Move `PHASE_5_AUDIT_TRACKER.md` to `_archive/` — completed 2026-10-01
- [x] Move `PHASE_5_FASTTRACK_VERIFICATION.md` to `_archive/` — completed 2026-10-01
- [x] Add `.github/ISSUE_TEMPLATE/new-pattern.md` — completed 2026-10-01
- [x] Add `.github/ISSUE_TEMPLATE/model-update.md` — completed 2026-10-01
- [x] Add `CONTRIBUTING.md` — completed 2026-10-01 (pattern conventions, CAF requirements, commit style, PR checklist)
- [x] Add CI GitHub Actions workflow `.github/workflows/caf-compliance.yml` — completed 2026-10-01 (CAF scan + terraform validate on PR)
- [x] Build `scripts/check-catalog-coverage.ps1` — completed 2026-10-01 (HTTP 200 check for all catalog source URLs)

---

### App Service runtimes and provider compatibility

- [x] Upgraded the [Serverless API](integration/serverless-api/README.md#hosting-and-runtime-support) to .NET 11 isolated and Linux Flex Consumption. The starter includes a side-by-side migration procedure for existing classic deployments.
- [ ] Review the remaining [component lifecycle findings](catalog/component-lifecycle-review.md), starting with unavailable services and runtimes past end of support.
- [ ] Confirm the [36 unresolved Azure Monitor category settings](catalog/diagnostic-category-review.md) against service-specific documentation or authorized deployment evidence.


- [x] Refreshed `web/app-service-landing-zone` (Node.js 24) and `web/multi-region-web-app` (.NET 10) in separate batches with AzureRM 4.58.0. Documented subscription ID, provider registration and state upgrade considerations in both starter READMEs.
- [x] Verified runtime configuration on each supported app and staging slot, exercised optional features, and documented the deployment and test CLI minimums. Local commands, versions, results and negative controls are in the [starter refresh log](STARTER_REFRESH_LOG.md). Live cloud and region availability still need verification before claiming deployment support.
- [x] Kept the Static Web Apps host out of the App Service runtime migration.
- [x] Basic and Multi-Region Web App now use standalone Terraform policies for the deployer and applications. Their READMEs document adoption of the existing inline deployer grant. Both starters passed local validation and mock tests.

---

## Completed (archive reference)

| Item | Completed | Notes |
|---|---|---|
| Patterns #1–#260 catalogued | Sep 2026 | Historical milestone. Current entry points and test outcomes are in the [repository audit](catalog/repository-audit.md). |
| `origin:` field added to all catalog entries | 2026-09-29 | `azure-architecture-center` or `custom` |
| `custom/` folder convention established | 2026-09-29 | New custom patterns go here |
| CAF assessments migrated to `<pattern>/assessment/` | 2026-09-29 | Old `CAF_ASSESSMENTS/` archived |
| Integration guides migrated to `<pattern>/assessment/` | 2026-09-29 | Old `INTEGRATION_GUIDES/` archived |
| `ai-ml/MODEL_INVENTORY.md` created | 2026-09-29 | 6-month review cadence |
| Rev B model updates (10 patterns) | 2026-09-29 | `gpt-4`→`gpt-4o`, ada-002→3-large |
| `MODEL_HISTORY.md` added to all 10 AI patterns | 2026-09-29 | Rev A/B history tracked |
