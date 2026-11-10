# Ten additional Azure team architecture documents

[Open the new gallery](../../../diagrams/architecture/team-next-ten-portfolio/v1/index.html) | [Previous 15 documents](../../../diagrams/architecture/team-review-portfolio/v1/index.html)

Selected the ten largest remaining top-level Terraform examples by declaration count,
excluding the prior 15 cases. Complexity here measures source declarations; it does not
claim deployment readiness. Each document has two configured topology maps, technical
comparison sheets where relevant, and source-linked configuration pages.

Coverage: **249 declarations across 101 Terraform files; 244 catalog resources; 1,505 safe projected settings; 115 sheets, including 20 topology maps.** Nine cases retain source diagnostics; serverless API is source-qualified. Neither status establishes provider validity or cloud parity.

## Review the detail

Start with [Batch pool settings](../../../diagrams/architecture/batch-compute-platform/v1/index.html#batch-pools-01),
[Container App runtime settings](../../../diagrams/architecture/container-apps-platform/v1/index.html#container-runtime-01),
[DNS resolver endpoints](../../../diagrams/architecture/private-endpoint-hub/v1/index.html#dns-endpoints-01),
and [Arc GitOps settings](../../../diagrams/architecture/arc-hybrid-platform/v1/index.html#gitops-config-01).
These expose configuration beyond the service boxes. The topology maps retain only
source-supported bindings and placement; missing implementation stays missing.

Use **Readable size** to inspect dense sheets, and search the sheet list for a setting
or resource. Open the SVG directly to follow links inside it; the HTML preview is an
image. Source file/line links are repository-relative. A local browser may display or
download Terraform source; GitHub renders its `#L` anchors. Each case includes one
multi-page Draw.io file containing native editable shapes, text, connectors and icons.

## Documents

| Architecture | Source | Declarations | Resources | Settings | Sheets |
|---|---|---:|---:|---:|---:|
| [CI/CD application hosting and data platform](../../../diagrams/architecture/devops-delivery-platform/v1/index.html) | `devops/cicd-pipeline-azure-devops` | 38 | 38 | 277 | 14 |
| [Azure Batch compute and data platform](../../../diagrams/architecture/batch-compute-platform/v1/index.html) | `compute/batch-processing-azure-batch` | 32 | 32 | 271 | 17 |
| [Private endpoint hub and DNS resolution](../../../diagrams/architecture/private-endpoint-hub/v1/index.html) | `networking/private-endpoint-hub` | 25 | 25 | 137 | 10 |
| [Virtual Desktop control plane and session hosts](../../../diagrams/architecture/virtual-desktop-platform/v1/index.html) | `compute/azure-virtual-desktop` | 24 | 22 | 127 | 11 |
| [Azure Arc hybrid management platform](../../../diagrams/architecture/arc-hybrid-platform/v1/index.html) | `industry/azure-arc` | 24 | 23 | 127 | 9 |
| [Foundry RAG application infrastructure](../../../diagrams/architecture/foundry-rag-platform/v1/index.html) | `ai-ml/azure-ai-foundry-rag` | 22 | 22 | 117 | 11 |
| [Container Apps microservices platform](../../../diagrams/architecture/container-apps-platform/v1/index.html) | `compute/container-apps-microservices` | 22 | 20 | 107 | 11 |
| [NAT egress and management networking](../../../diagrams/architecture/nat-egress-platform/v1/index.html) | `networking/nat-gateway-secure-egress` | 21 | 21 | 115 | 11 |
| [Foundry agent baseline infrastructure](../../../diagrams/architecture/foundry-agent-platform/v1/index.html) | `ai-ml/azure-ai-foundry-agent-baseline` | 21 | 21 | 105 | 11 |
| [Serverless API and data platform](../../../diagrams/architecture/serverless-api-platform/v1/index.html) | `integration/serverless-api` | 20 | 20 | 122 | 10 |

## Material source findings

- NAT: attachment resources reference undeclared `azurerm_subnet.main` and
  `azurerm_network_security_group.main`. No working NAT-to-workload attachment,
  effective NSG filtering or flow logging is drawn from those broken references.
- Virtual Desktop: VMs, the host pool and workspace exist as declarations, but there
  is no VM enrollment/domain-join extension or FSLogix mount configuration. Duplicate
  Log Analytics declarations are recorded without selecting a winner.
- Container Apps: the app family, images, CPU/memory, scaling and conditional ingress
  are on the runtime/configuration sheets. Duplicate workspaces remain unresolved.
  The verified environment icon is used; a general app icon substitution is not assumed
  approved. App declarations are tables under their environment.
- Arc: GitOps branch/path and sync settings are documented. Machine extensions accept
  external machine IDs; no machine inventory is invented. A repeated `count` attribute
  remains a source conflict. Policy bodies/protected settings are omitted.
- Foundry agent baseline: two Machine Learning workspaces are named hub/project, but
  their blocks do not declare Hub/Project kind or the corresponding binding. No agent,
  tool connection or workflow is invented from the example's name.
- RAG: infrastructure and endpoint references are present; Search index/indexer, vector
  schema and a running retrieval pipeline are not declared in the selected Terraform.
- Private endpoint hub: external spoke IDs remain inputs. Resolver endpoints are
  documented; no forwarding ruleset or client-side resolution is inferred.
- Batch: pool image, scaling templates, endpoint ports and identity are documented;
  jobs and tasks are outside the source scope. Identity grants do not prove data access.
- CI/CD: the selected source provisions hosting and dependencies. Pipeline YAML,
  release execution and slot swaps are outside the selected Terraform scope.
- Serverless: the APIM backend/API URL references the Function host. Actual function
  routes, authentication and Cosmos queries were not exercised.

Every declaration has a coverage entry. Conflicting declarations are excluded from
resolved resource cards and retained in the findings/coverage ledger. Every safe
projected setting is on a configuration page with its source location. Excluded fields
have an omission ledger; this is not a dump of secrets or arbitrary configuration bodies.
Input defaults remain labeled separately from expressions. Count/for_each families and
dynamic blocks are not expanded into pretend deployed instances. Role assignments and
references establish configured relationships, not effective access or running traffic.

## Microsoft references

Each case retains its original Microsoft link. Eight originals were retrievable during
review, including redirects. The Batch and RAG original URLs could not be retrieved and
are explicitly marked as such; no replacement or article parity is invented. The NAT
link is service documentation, not an Architecture Center article. Redirects/current
URLs and review status are recorded in each `case.json` and the frozen `cases.json`.
The local IaC remains the source of truth for these documents.

## Verification and repeatability

- [Source/export checks](validation.json): independent declaration counts, all projected
  settings on sheets, exact connector evidence, source lines, conflict exclusion,
  stale-source rejection, deterministic generation, native Draw.io structure, and
  orthogonal topology connectors that avoid unrelated service cards.
- [Browser checks](browser-final.json): all 115 sheet images, navigation, search,
  filters, reset, fit/readable-size controls, desktop/mobile overflow and gallery.
- [SVG rendering](preview-review.json): every sheet rendered in Edge with text bounds
  checked. [Review images](review/) include all-case contact sheets, every topology and
  matrix sheet, and the first configuration page per case. Contact sheets were reviewed
  for overall layout; selected full-size maps, matrices and configuration pages were
  inspected at useful zoom. This is not a claim that every value was manually audited.
- [Saved-package replay and previous-15 preservation](replay.json): regenerated bytes
  are compared using bundled icons and pinned source/runtime/authoring hashes.
- [Local links and source anchors](link-check.json).
- [Publication record](publication.json) and [authoring instructions](../../../diagrams/architecture/authoring/team-next-ten-2026-10-25/README.md).

Replay uses `saved-package-check.py` and the unchanged package builders. The inherited
`build.py --replay` CLI calls a new-output guard before its replay branch and therefore
rejects existing output folders. The evaluation wrapper avoids that command limitation
without editing any frozen Python/JSON authoring or published bundle.

All artifacts are saved in this target repository under `ADLC_Docs/`. Source IaC and
previous packages remain unchanged. No Terraform/OpenTofu executable, provider
validation, state ingestion, Azure CLI, Kubernetes discovery or data-plane inspection
was run. Native Draw.io editor behavior and PDF export remain untested. These curated
Terraform examples do not establish Bicep/ARM support or arbitrary-repository layout.
