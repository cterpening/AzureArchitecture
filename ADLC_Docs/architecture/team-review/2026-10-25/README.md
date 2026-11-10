# Azure team source documentation review

[Open all 15 team documents](../../../diagrams/architecture/team-review-portfolio/v1/index.html).

The 15 cases have been rebuilt for engineering review from their selected Terraform source directories. Configured topology maps now carry source settings and link to companion configuration sheets. Dedicated comparison sheets expose NSG/firewall rules, routes, AKS pools, data entities and messaging settings where those declarations exist. Original Microsoft reference links are retained on every case page; the local IaC defines the documented architecture.

Coverage: 553 declarations across 166 Terraform files; 534 catalog resources; 3,707 safe projected settings; 235 sheets, including 32 topology maps. 13 cases remain diagnostic drafts. A reader-qualified status does not establish provider validity or a deployed environment.

## Start the review

- Use the left sheet list for navigation and search for fields such as `node_count`, `default_ttl`, `destination_port_ranges` or `next_hop_type`. The chapter filter separates topology, technical comparisons and service configuration.
- Use **Readable size** for dense sheets. The canvas scrolls within the document. Open the full-size SVG to follow links inside a diagram; the HTML image preview itself is not interactive.
- The source catalog is searchable and has file/line links. Local browsers may show or download the Terraform file; GitHub renders its `#L` line anchors.
- Each document has a multi-page Draw.io export with native shapes, text, editable bound connectors and embedded icons.
- Compare [zero-trust NSG rules](../../../diagrams/architecture/zero-trust-firewall/v5/index.html#rules-01), [AKS pools](../../../diagrams/architecture/aks-secure-baseline/v3/index.html#node-pools-01), and [gaming data entities](../../../diagrams/architecture/gaming-platform/v2/index.html#data-entities-01) first. These demonstrate the extra depth beyond service boxes.

## Documents

| Architecture | Version | Declarations | Catalog resources | Settings | Sheets | Source status |
|---|---|---:|---:|---:|---:|---|
| [Zero-trust firewall architecture](../../../diagrams/architecture/zero-trust-firewall/v5/index.html) | v5 | 41 | 40 | 301 | 18 | diagnostic-draft |
| [Hub and spoke network architecture](../../../diagrams/architecture/hub-spoke/v5/index.html) | v5 | 24 | 20 | 97 | 9 | diagnostic-draft |
| [Secure hybrid network architecture](../../../diagrams/architecture/secure-hybrid/v5/index.html) | v5 | 41 | 33 | 322 | 18 | diagnostic-draft |
| [Private AKS platform architecture](../../../diagrams/architecture/aks-secure-baseline/v3/index.html) | v3 | 23 | 23 | 185 | 15 | diagnostic-draft |
| [Enterprise AI chat architecture](../../../diagrams/architecture/ai-chat-baseline/v3/index.html) | v3 | 78 | 78 | 551 | 28 | source-qualified-draft |
| [Gaming backend platform](../../../diagrams/architecture/gaming-platform/v2/index.html) | v2 | 62 | 62 | 431 | 26 | diagnostic-draft |
| [SAP infrastructure and HANA storage](../../../diagrams/architecture/sap-platform/v2/index.html) | v2 | 58 | 56 | 428 | 21 | diagnostic-draft |
| [IoT telemetry processing](../../../diagrams/architecture/iot-telemetry/v2/index.html) | v2 | 47 | 47 | 358 | 19 | diagnostic-draft |
| [Streaming analytics and SQL outputs](../../../diagrams/architecture/streaming-analytics/v2/index.html) | v2 | 35 | 35 | 225 | 15 | diagnostic-draft |
| [Event-driven integration](../../../diagrams/architecture/event-integration/v2/index.html) | v2 | 32 | 32 | 156 | 14 | diagnostic-draft |
| [Application Gateway and API Management](../../../diagrams/architecture/api-gateway-platform/v2/index.html) | v2 | 29 | 29 | 220 | 13 | source-qualified-draft |
| [Mission-critical regional platform](../../../diagrams/architecture/mission-critical-platform/v2/index.html) | v2 | 23 | 21 | 134 | 12 | diagnostic-draft |
| [MLOps workspace and compute](../../../diagrams/architecture/mlops-platform/v2/index.html) | v2 | 22 | 22 | 117 | 10 | diagnostic-draft |
| [Synapse analytics platform](../../../diagrams/architecture/synapse-platform/v2/index.html) | v2 | 19 | 17 | 95 | 8 | diagnostic-draft |
| [PostgreSQL private database platform](../../../diagrams/architecture/postgresql-platform/v2/index.html) | v2 | 19 | 19 | 87 | 9 | diagnostic-draft |

## Accuracy and remaining boundaries

Every declaration has a coverage-ledger entry. Conflicting declarations have no selected winner. Every projected setting is present on configuration sheets; excluded or unsupported fields are named in the unprojected-field ledger. Configuration grouping aids navigation and does not establish resource containment.

Input defaults remain labeled separately from expressions; values are not evaluated. Count/for_each and dynamic blocks remain symbolic declaration families. Every topology connector is backed by the exact source reference. Connections do not establish working traffic, reachability, effective permissions or runtime health. The documents retain source errors instead of filling gaps from the Microsoft reference.

The gaming source, for example, declares a two-node system pool, game-session TTL of 86400, player partition key `/playerId`, and an inbound NSG deny at priority 4096. Zero-trust rule summaries retain plural destination ports (3389 and 22). These are declared settings, not observed cloud values.

The approved Synapse icon is used with an explicit Spark pool label. ML compute cluster/instance declarations are documented as configuration tables; no unapproved icon substitution was made. Previous packages and authoring snapshots are preserved.

No source IaC was changed. No Terraform/OpenTofu executable, provider validation, state ingestion, Azure collection, Kubernetes workload discovery, SQL query or storage-object inspection was run. This corpus tests Terraform source documentation; it does not establish Bicep/ARM support or arbitrary-repository portability. Native Draw.io editor interaction and PDF export remain untested.

## Verification evidence

- [Source and export checks](validation.json): independent declaration counts, complete projected-setting coverage, source-line and connector evidence, conflict exclusion, stale-source rejection, deterministic generation and Draw.io cell structure.
- [Browser checks](browser-final.json): every sheet image, navigation, search, filters, reset, fit/readable size and desktop/mobile layout.
- [SVG rendering checks](preview-review.json): rendered text bounds on every sheet; [review images](review/) include all-case contact sheets and selected full-size views. Contact-sheet inspection covers layout, not every value at reading size; selected maps, matrices and configuration pages were inspected at useful zoom.
- [Saved package replay and prior-version preservation](replay.json).
- [Local links and source anchors](link-check.json).
- [Publication record](publication.json) and [frozen authoring instructions](../../../diagrams/architecture/authoring/team-review-2026-10-25/README.md).

Automated checks establish documented evidence and export consistency, not architectural completeness or visual acceptance. The next review should judge whether the map plus detailed sheets answers the team's implementation questions; adding more architectures is not the next quality gate.
