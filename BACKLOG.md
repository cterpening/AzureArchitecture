# AzureSandbox Backlog

This is the single source of truth for all planned work. Items are ordered by priority within each section. Move items to `_archive/BACKLOG_DONE.md` when complete rather than deleting them.

**Last updated:** 2026-09-29

---

## 1. CAF Compliance — Automated Scan + Code Fixes

> Source: PHASE_5_AUDIT_TRACKER.md (14 patterns manually audited May 2026) + conversation 2026-09-29

### 1a. Automated compliance scan script (not yet built)
- [ ] Build `scripts/caf-scan.ps1` — scans all `main.tf` files, reports per-pattern:
  - All 6 mandatory tags present (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`)
  - Managed identity used (not keys/passwords)
  - Diagnostic settings present
  - Output: markdown compliance table saved to `scripts/caf-scan-report.md`

### 1b. Known tag gaps (from Phase 5 audit — fix these now)
- [ ] Rename `Project` → `Workload` tag in: `web/basic-web-application`, `integration/serverless-api`, `web/static-website`, `web/multi-region-web-app`
- [ ] Rename `Purpose` → `Workload` tag in: `integration/event-hubs-functions-performance`
- [ ] Add all 6 mandatory tag defaults to (currently empty `{}`): `integration/event-driven-architecture`, `data/data-lake-with-azure-data-lake-storage`, `devops/cicd-pipeline-azure-devops`, `ai-ml/azure-openai-chat-baseline`, `data/real-time-analytics-stream-analytics`, `networking/secure-hybrid-network`, `compute/batch-processing-azure-batch`
- [ ] Add `DataClassification` tag to all data/ai-ml workloads (critical gap)

### 1c. Known diagnostic settings gaps
- [ ] Make diagnostic settings unconditional in: `web/static-website`, `integration/event-hubs-functions-performance`, `web/multi-region-web-app`, `integration/event-driven-architecture`, `data/data-lake-with-azure-data-lake-storage`

### 1d. Known managed identity gaps
- [ ] Add managed identity to `data/data-lake-with-azure-data-lake-storage`
- [ ] Verify managed identity used in batch pool config: `compute/batch-processing-azure-batch`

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
- [ ] `data/data-lake-with-azure-data-lake-storage` *(Phase 5 partial — needs full 5-pillar refresh)*

---

## 3. Architecture Center Coverage — New Patterns

> The Azure Architecture Center publishes ~1,000 articles.
> This repo directly covers ~46 with `origin: azure-architecture-center`.
> New patterns go in `<category>/<slug>/` with source URL pointing to the article.

### High-value gaps identified (not yet implemented)

**Reliability / Mission-Critical**
- [ ] Mission-critical baseline (web tier) — `reliability/mission-critical-web/` — [source](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-mission-critical/mission-critical-intro)
- [ ] Deployment stamps pattern — `reliability/deployment-stamps/` — [source](https://learn.microsoft.com/en-us/azure/architecture/patterns/deployment-stamp)
- [ ] Health endpoint monitoring — `reliability/health-endpoint-monitoring/` — [source](https://learn.microsoft.com/en-us/azure/architecture/patterns/health-endpoint-monitoring)

**AI / ML**
- [ ] Azure AI Search + semantic ranking — `ai-ml/ai-search-semantic/` — [source](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/rag-solution-design-and-evaluation-guide)
- [ ] Document intelligence pipeline — `ai-ml/document-intelligence-pipeline/`
- [ ] Responsible AI dashboard — `ai-ml/responsible-ai/`

**Data**
- [ ] Real-time analytics with Microsoft Fabric — `data/fabric-real-time-analytics/` — [source](https://learn.microsoft.com/en-us/azure/architecture/data-guide/fabric/fabric-where-to-start)
- [ ] ETL/ELT with Data Factory + Synapse — `data/etl-data-factory-synapse/` — [source](https://learn.microsoft.com/en-us/azure/architecture/data-guide/relational-data/etl)
- [ ] Modern analytics with Databricks — `data/databricks-modern-analytics/` — [source](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-databricks-modern-analytics-architecture)

**Networking**
- [ ] Azure Virtual WAN — `networking/virtual-wan/`
- [ ] ExpressRoute + VPN coexistence — `networking/expressroute-vpn-coexist/`

**Security**
- [ ] Zero Trust network access — `security/zero-trust-access/`
- [ ] Privileged Identity Management (PIM) — `security/pim/`

**Disaster Recovery**
- [ ] DR for Azure SQL with auto-failover — `disaster-recovery/sql-auto-failover/`
- [ ] Cross-region AKS DR — `disaster-recovery/aks-cross-region/`
- [ ] Azure Backup for VMs (policy-driven) — `disaster-recovery/backup-policy-vms/`

### Process for adding new patterns
1. Check [Architecture Center changelog](https://learn.microsoft.com/en-us/azure/architecture/changelog) for new articles
2. Add pattern following folder convention in `CONTINUATION_PROMPT.md`
3. Set `origin: azure-architecture-center` and link the specific article URL

---

## 4. Architecture Center Tracking — Stay Current

> Mechanism to detect new/updated Architecture Center articles.

- [ ] Build `scripts/check-catalog-coverage.ps1`:
  - Reads all `source:` URLs from `catalog/azure-architecture-catalog.yaml`
  - Checks each URL still returns HTTP 200 (no 404s / retired articles)
  - Outputs: broken links report + count of catalog entries vs known article count
- [ ] Set up GitHub Actions scheduled workflow (weekly):
  - Poll Architecture Center RSS feed for new articles
  - Compare against catalog source URLs
  - Open a GitHub issue for any new article not yet in catalog
- [ ] Add quarterly manual step: review [Architecture Center changelog](https://learn.microsoft.com/en-us/azure/architecture/changelog), add new articles to backlog section 3 above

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

- [ ] Move `PHASE_5_AUDIT_TRACKER.md` to `_archive/` once 1b/1c/1d above are complete
- [ ] Add `.github/ISSUE_TEMPLATE/new-pattern.md` — standard template for proposing a new pattern
- [ ] Add `.github/ISSUE_TEMPLATE/model-update.md` — standard template for flagging a model retirement
- [ ] Add `CONTRIBUTING.md` — how to add a pattern, CAF requirements, commit conventions
- [ ] Consider adding a CI GitHub Actions workflow that runs `terraform validate` on PR for changed patterns

---

## Completed (archive reference)

| Item | Completed | Notes |
|---|---|---|
| Patterns #1–#260 implemented | Sep 2026 | Terraform + Bicep, all validated |
| `origin:` field added to all catalog entries | 2026-09-29 | `azure-architecture-center` or `custom` |
| `custom/` folder convention established | 2026-09-29 | New custom patterns go here |
| CAF assessments migrated to `<pattern>/assessment/` | 2026-09-29 | Old `CAF_ASSESSMENTS/` archived |
| Integration guides migrated to `<pattern>/assessment/` | 2026-09-29 | Old `INTEGRATION_GUIDES/` archived |
| `ai-ml/MODEL_INVENTORY.md` created | 2026-09-29 | 6-month review cadence |
| Rev B model updates (10 patterns) | 2026-09-29 | `gpt-4`→`gpt-4o`, ada-002→3-large |
| `MODEL_HISTORY.md` added to all 10 AI patterns | 2026-09-29 | Rev A/B history tracked |
