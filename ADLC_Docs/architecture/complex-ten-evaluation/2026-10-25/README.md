# Ten more Azure architecture examples

[Open the gallery](../../../diagrams/architecture/complex-ten-portfolio/v1/index.html) · [Compare the earlier five](../../../diagrams/architecture/composed-portfolio/v2/index.html)

Created on 2026-10-25 from Terraform in `C:\src-IBM\AzureArchitecture`, using the accelerator at `C:\src-IBM\AgenticDevelopment`. All generated artifacts are under the target's `ADLC_Docs/`. The source IaC and earlier portfolios were preserved.

Ten additional portfolios provide 20 diagrams: one overview and one engineering sheet each. Every portfolio includes HTML, standalone SVGs, two editable Draw.io sheets, Azure icons, source references, searchable configuration, a full declaration ledger, and a saved composition. The ledger accounts for **346 declarations across 106 Terraform files**. **340 non-conflicting resources** enter the configuration catalog; six conflicting declarations stay explicitly recorded in the ledger.

These were selected from 267 Terraform examples for different kinds of complexity: network placement, stateful services, event routes, identities, multi-region declarations and service configuration. Source size is not the same as a complete deployable system. PostgreSQL is a focused configuration-depth case; gaming and SAP are the largest source inventories.

| Portfolio | Declarations | Catalog resources | Source-reader status | Original reference |
|---|---:|---:|---|---|
| [Gaming backend platform](../../../diagrams/architecture/gaming-platform/v1/index.html) | 62 | 62 | diagnostic-draft | [Microsoft](https://learn.microsoft.com/en-us/gaming/azure/reference-architectures/multiplayer) |
| [SAP infrastructure and HANA storage](../../../diagrams/architecture/sap-platform/v1/index.html) | 58 | 56 | diagnostic-draft | [Microsoft](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/sap/sap-overview) |
| [IoT telemetry processing](../../../diagrams/architecture/iot-telemetry/v1/index.html) | 47 | 47 | diagnostic-draft | [Microsoft](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/iot) |
| [Streaming analytics and SQL outputs](../../../diagrams/architecture/streaming-analytics/v1/index.html) | 35 | 35 | diagnostic-draft | [Microsoft](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/data/stream-processing-stream-analytics) |
| [Event-driven integration](../../../diagrams/architecture/event-integration/v1/index.html) | 32 | 32 | diagnostic-draft | [Microsoft](https://learn.microsoft.com/en-us/azure/architecture/guide/architecture-styles/event-driven) |
| [Application Gateway and API Management](../../../diagrams/architecture/api-gateway-platform/v1/index.html) | 29 | 29 | source-qualified-draft | [Microsoft](https://learn.microsoft.com/en-us/azure/architecture/microservices/design/gateway) |
| [Mission-critical regional platform](../../../diagrams/architecture/mission-critical-platform/v1/index.html) | 23 | 21 | diagnostic-draft | [Microsoft](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-mission-critical/mission-critical-intro) |
| [MLOps workspace and compute](../../../diagrams/architecture/mlops-platform/v1/index.html) | 22 | 22 | diagnostic-draft | [Microsoft](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/machine-learning-operations-v2) |
| [Synapse analytics platform](../../../diagrams/architecture/synapse-platform/v1/index.html) | 19 | 17 | diagnostic-draft | [Microsoft](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/dataplate2e/data-platform-end-to-end) |
| [PostgreSQL private database platform](../../../diagrams/architecture/postgresql-platform/v1/index.html) | 19 | 19 | diagnostic-draft | [Microsoft](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/overview) |

## Initial evaluation

The useful improvement is the combination of a readable composition and a searchable source-backed inventory. The strongest starting reviews are **IoT** for a connected processing story, **SAP** for subnet placement and disk relationships, and **PostgreSQL** for operational settings. Those three test quite different needs without requiring a customer to read every Terraform block.

Source accuracy and repeatability are stronger than visual automation at this stage. The 1,104 automated checks pass, including independent declaration counts, exact connector references, canonical-graph coverage, network placement, icon presence, Draw.io structure, diagram geometry, deterministic builds and deliberate changed-input failures. This is evidence for these ten curated recipes. It is not a guarantee for arbitrary Azure code.

The main visual weakness remains uneven depth. Some engineering sheets communicate grants clearly but are sparse and depend heavily on the configuration explorer. We should judge whether key settings belong on the sheet, in an expandable resource panel, or on a separate service-detail page. A complete inventory should not force every resource onto the overview.

Repeatability currently means frozen source fingerprints plus saved layouts and byte-identical regeneration. The batch does not establish automatic draft quality for an unseen architecture, layout stability after a substantive code change, or preservation of edits imported from Draw.io. Those need explicit acceptance tests next.

## Evidence and limits

- [Automated validation](validation.json): 10 cases, 20 views, 1,104 checks.
- [Browser review](browser-review.json): local HTML behavior, local links, assets and narrow-screen layout.
- [Visual review](visual-review.json): agent inspection of all 20 SVG previews; customer acceptance is pending.
- [Saved-package replay](replay.json): byte comparisons using bundled icons, including the earlier five portfolios.
- [Review worksheet](review-scorecard.csv): blank 1–5 customer/architect ratings and notes; no acceptance scores invented.
- [Authoring and replay instructions](../../../diagrams/architecture/authoring/complex-ten-2026-10-25/README.md).

Nine cases retain source errors such as undeclared locals or duplicate declarations. The API gateway case passes the reader's qualification checks. None has been validated with a Terraform/OpenTofu provider or a live Azure deployment. Conditions, counts, variables and unresolved expressions remain symbolic. This batch reads Terraform only; Bicep/ARM comparison and a native OpenTofu fixture remain future coverage.

Original Microsoft URLs are preserved alongside the current destination and review date in each case file. Some old links redirect to product landing pages. The Synapse reference now describes Fabric; these diagrams continue to show the actual Synapse Terraform. The article is context, not a source of invented resources or connectors.

The ML compute and Spark icon substitutions were left unapproved. Their configuration is grouped under the corresponding workspace, using the actual workspace's verified service icon; no substitute icon is asserted. All compute/pool resources remain in the ledger and configuration explorer.

No cloud runtime inventory, Kubernetes workloads, database schemas/rows, or storage object/file metadata was collected. No claims are made about operational traffic, effective permissions, successful failover or deployment health. Draw.io sheets have editable cells and reference bindings; desktop Draw.io interaction has not been exercised.

## Review together

1. Open IoT overview: can a customer explain ingestion and destinations within a minute?
2. Open SAP overview and engineering: are placement, backend bindings and disk attachments understandable without assuming SAP application installation or replication?
3. Open PostgreSQL engineering: are the settings visible at the right level for an architect?
4. Check gaming and regional AKS: do the explicit missing connections help identify source gaps, or dominate the customer story?
5. For any case, find a resource in the explorer and follow a source link. Decide which three settings deserve prominence in the diagram.

Record separate scores for source fidelity, overview readability, engineering depth, customer usefulness and navigation. A factual error is a blocker regardless of visual score. Curated replay is measured separately; automatic layout quality and live-cloud agreement are untested, not passing scores.

## Backlog emerging from this batch

| Priority | Improvement | Acceptance target |
|---|---|---|
| Next | Promote per-service settings into optional detail panels | Network, data and compute views expose a reviewed small set of useful settings with exact source links. |
| Next | Separate customer presentation from engineering evidence | Both views use the same facts and stable resource IDs; necessary uncertainty remains visible without filling the overview with diagnostics. |
| Next | Validate layouts against an unseen fixture | Produce a usable automatic draft, then save deliberate layout changes and preserve them on regeneration. |
| Next | Detect semantic changes | Changing a subnet, route, role or default updates the relevant view and flags stale annotations; unrelated layout remains stable. |
| Next | Resolve missing icon choices | Record approved ML compute and Spark mappings before introducing standalone symbols. |
| Next | Bicep/OpenTofu comparison | Equivalent source examples yield equivalent canonical relationships and honest unresolved-value handling. |
| Later | Provider and live Azure reconciliation | Compare declared, planned and observed resources without mixing those evidence levels. |
| Later | Kubernetes and data-service drill-down | Add workloads and safe storage/database metadata through explicit read-only collection scopes and provenance. |
| Later | Draw.io edit import and PDF acceptance | Preserve intended customer edits; verify labels, page breaks and source qualifications in the exported deliverable. |
