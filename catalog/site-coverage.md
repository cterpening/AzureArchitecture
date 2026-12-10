# Website coverage mappings

The companion website uses the reviewed article-to-starter relationships in the Architecture Center inventory. Each `catalog_mapped` architecture and `guidance_mapped` guide supplies its canonical Microsoft Learn URL, title and starter IDs. The exporter resolves those IDs to folders in the starter catalog. Planned scenarios and related-code candidates appear in the coverage report. [Architecture Center inventory](architecture-center-inventory.json) · [Coverage report](architecture-center-coverage.md)

Articles use their stable inventory IDs on the website. An existing public ID such as `hub-spoke` can be retained through an alias. [Public ID aliases](site-mappings.json)

The December 9 Microsoft index snapshot covers 505 English Architecture Center pages. After the December 10 implementation review, 78 of its 206 architecture scenarios map to a starter in both infrastructure formats. Seven guidance articles also map to starters. Together these 85 articles link to 69 distinct starter folders. For the remaining 128 architecture scenarios, reviewers identified 94 with related code and missing capabilities and 34 with no matching starter. [Coverage report](architecture-center-coverage.md) · [Active backlog](../BACKLOG.md)

The AVM assessment covers all 279 starter folders. The exporter reads verification for the reviewed article mappings in this repository. The Hub-spoke export includes all four implementations. [Catalog-wide AVM assessment](avm-assessment.md)

## GitHub starter links

Each reviewed mapping supplies a **View starter on GitHub** link alongside the Microsoft Learn source. The Hub-spoke README links to `terraform/` for native Terraform, `bicep/` for Bicep and both AVM folders. It also lists the local test commands. [Hub-spoke starter README](https://github.com/cterpening/AzureArchitecture/blob/main/networking/hub-spoke-topology/README.md)

The `starters` array contains a `name` and a GitHub README `url` for each distinct mapped folder. Historical catalog IDs sharing a folder produce one link, labeled with the first mapped entry’s title. Check that new destinations open while signed out, regenerate the asset, then publish it to the companion site. [Companion site](https://cterpening.github.io/azure-architecture-starter-site/) · [Site repository](https://github.com/cterpening/azure-architecture-starter-site)

## Generate the public asset

Run the exporter from the repository root with PowerShell 7.

```powershell
pwsh -NoProfile -File scripts/export-site-coverage.ps1 -OutputPath /path/to/coverage.js
```

Review and publish the generated `coverage.js` to the website repository. For a reviewed implementation subset, the exported `scope` field describes what the starter covers and outstanding work. For open articles, regenerate the companion site's `worklist.js` from the same inventory so its next steps and related links match the coverage report. [Site build commands](https://github.com/cterpening/azure-architecture-starter-site#readme)
The export includes the public ID, article title and kind, Microsoft source URL, available formats, mapping
status, starter links and a `variants` list. Each variant has a fixed ID (`terraform`, `bicep`,
`avm_terraform` or `avm_bicep`) and its own `verification` value. A checked-in entry
with recorded local checks can report `offline_passed`. Other available entries
report `unverified`. The exporter omits variants with no entry point and rejects
a catalog verification record whose entry point is missing. A missing mapped
README, duplicate public mapping or noncanonical source URL also stops the export.

## Reconcile the website and the repository

Use Microsoft's Browse inventory and table of contents for article discovery. Record each reviewed relationship in the Architecture Center inventory with the corresponding starter IDs. Several starters can map to the same article, and a starter can support several reviewed scenarios. Record the implemented scope in the coverage report. [Microsoft Browse](https://learn.microsoft.com/en-us/azure/architecture/browse/) · [Coverage report](architecture-center-coverage.md)

A starter has two separate verification records (Terraform and Bicep). Record
the test path, what passed, and the evidence commit. `offline_passed` means
offline checks passed at that revision, not that a cloud deployment succeeded.
Hub-spoke is the reference. Its overall implementation status is separate
from those checks. Do not infer parity from two files existing.

### Initial reconciliation history

| Starter | What to reconcile before claiming public coverage |
| --- | --- |
| Hub-spoke | One article maps to four implementations: original Terraform and Bicep, and their two AVM variants. The site export distinguishes their verification statuses. The [starter README](../networking/hub-spoke-topology/README.md) describes each variant and its checks. |
| Basic App Service | The private inventory confirms a partial variant of the [current basic web app article](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/basic-web-app). A public mapping still requires review. |
| Private Endpoint Hub | [Microsoft's Private Link guide](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network) resolves but isn't in the current public listing by that URL. Check whether to index the guide separately; compare DNS and resolver scope before mapping. |
| App Service Landing Zone | The [zone-redundant baseline](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant) is indexed. Both private starters passed offline Node.js 24 checks. Any future mapping should describe the outbound VNet integration and disclose the missing WAF gateway, private ingress and zone redundancy. |
| Multi-Region Web App | The private catalog now links to [Microsoft's multi-region App Service guidance](https://learn.microsoft.com/en-us/azure/architecture/web-apps/guides/multi-region-app-service/multi-region-app-service). Any future public mapping should identify the Traffic Manager DNS variant and disclose that Front Door and SQL data failover are outside this starter. |
| Static Web Apps | The old site-plus-API link could not be verified. Keep this as a host-only starter and don't advertise an integrated API. |

When adding coverage, verify both entry points, run each format's offline tests
for the default and one meaningful variation, and record intentional omissions.
Publish the reviewed mapping and its starter README links. The repository
inventory below contains the full comparison.

<a id="private-architecture-center-inventory"></a>

## Architecture Center inventory

The [coverage table](architecture-center-coverage.md) is the human-readable view of the [machine-readable inventory](architecture-center-inventory.json). Each article has a stable `aac-` ID derived from Microsoft's document ID. The reconciliation preserves the existing ID when the URL or Microsoft document identity continues across refreshes.

- Follow the Browse API's `@nextLink` until exhausted. Require one distinct English card per advertised result and a consistent count across pages. The browser itself uses this endpoint to populate its cards. [Microsoft Browse](https://learn.microsoft.com/en-us/azure/architecture/browse/)
- Traverse every linked node in the official TOC and compare the count, including repeated links, to Microsoft's published total. Resolve in-scope pages to their HTML canonical URLs. Retain the separate external navigation links for traceability. [English Architecture Center TOC](https://learn.microsoft.com/en-us/azure/architecture/toc.json)
- Use Microsoft's reference architecture, example scenario and solution idea topic metadata for concrete architectures. The [reviewed scope decisions](architecture-center-scope.json) also identify concept articles that describe specific deployment topologies. Design patterns, best practices, comparisons and navigation remain individually listed. Reassess new concept pages when reviewing drift.
- Match the recorded catalog source to its canonical URL. Explicitly reviewed redirects may match a partial variant. A redirect to a broader or different subject requires review. HTTP 404 or 410 is recorded as source not found. Other failures remain unresolved. The [historical source review](architecture-center-coverage.md#historical-sources-with-no-verified-replacement) records related Microsoft guidance or architecture variants for missing sources. These candidates require evidence of document continuity before they can replace the historical source. A source URL match describes a relationship and still requires starter-specific fidelity review.
- Record a planned Terraform or Bicep gap for a concrete article without a matching starter entry in that language. Historical catalog IDs sharing one directory remain intact. Uncatalogued starter folders and their README references appear separately. Custom origins stay custom even when they cite a Microsoft article.
- Look for native Terraform in each catalogued starter’s `terraform/` folder and the main Bicep template in `bicep/` or at the starter root. Split Bicep fragments without a documented entry are listed as missing. This includes reusable modules and nested `custom/<category>/<starter>` folders. Archive, template, documentation and tooling folders are excluded. Three assessment-only directories (`compute/batch-processing`, `data/azure-synapse-analytics-e2e`, `database/azure-cosmosdb-multi-region`) contain no IaC. Separate offline test and deployment records govern readiness.

### December 8, 2026 reconciliation

The [quarterly changelog review](quarterly-architecture-center-review.md) records every announced new and updated article from October through 8 December, together with the procedure for quarter close. The [scenario review](architecture-scenario-reviews.json) records the comparison for each of the 187 originally open architectures. Seven existing starters cover a verified infrastructure subset, 123 articles have related code, and 57 have no matching starter identified. The resulting worklist contains 180 architecture articles without confirmed coverage. Infrastructure subsets have per-language evidence and preserve the source URL and origin of the local starter.

All 28 mapped scenarios have workload entry points in both languages. File Sync supports a staged identity grant and cloud endpoint. Cross-region AKS supports opt-in clusters and caller-supplied ingress endpoints. For Foundry chat, the Bicep workload sample deploys App Service, Azure OpenAI, Search, Cosmos DB and private networking. Its original JSON sample still creates only the resource group. [File Sync](../storage/azure-file-sync/README.md) · [Cross-region AKS](../disaster-recovery/aks-cross-region/README.md) · [Chat Bicep options](../ai-ml/azure-openai-chat-baseline/bicep/README.md)

All 269 active folders are registered under 277 stable catalog IDs. The provenance review covers the 55 catalog IDs that previously lacked a URL and the 18 newly registered folders. For the last 60 open records, the original starter indexes supplied 58 citations matched by folder and title. The remaining two starter assessments explicitly identify the SQL Database security overview and a custom network security module. The review records the file and Git revision behind each decision. These citations establish which references the repository used. They do not establish Microsoft authorship of the IaC. [Starter provenance review](starter-provenance-review.json)

Of the 58 historical index URLs, 56 still resolve. The catalog preserves the original APIM/Event Grid and Sovereign Landing Zone index URLs in the provenance record and links the separate live sources cited in their starter assessments. The multi-region active-active URL now leads to a single-region, zone-redundant design. Its relationship is recorded as a scope mismatch. [Source decisions](architecture-center-scope.json)

Twelve other catalog IDs retain their original Architecture Center citations. The 11 distinct URLs still returned HTTP 404 on 8 December. A historical upstream snapshot contained no exact path match or redirect for these URLs in its tree, path history or 1,714 redirect entries. The published redirect for the former Azure OpenAI gateway guide provides a positive control. The Red Hat OpenShift and Azure Machine Learning batch starters also have separate product references in the repository's historical index. The related pages remain individually documented pending evidence of a successor. [Historical source table](architecture-center-coverage.md#historical-sources-with-no-verified-replacement), [archived upstream redirect file](https://github.com/deisterhold/architecture-center/blob/c26c4eb086f6443a8e1e81cc59faa683207e1b70/.openpublishing.redirection.json)

Every formerly ambiguous redirect has a recorded disposition in [scope decisions](architecture-center-scope.json). Product guidance and broad navigation count separately from Architecture Center implementations. Reopen these decisions if Microsoft changes the canonical destination or new evidence identifies the specific previous design.

### December 9, 2026 first implementation pass

A fresh comparison of the English Browse results and table of contents returned the same 505 pages. Of 207 architecture scenarios, 35 now have a tested or previously confirmed relationship to a starter with Terraform and Bicep. The other 172 have individual worklist records. For 124, the review identifies a related starter and the missing behavior. For 48, it identifies the workflow for which no starter was found. [Articles with no matching starter](architecture-center-coverage.md#articles-with-no-matching-starter) · [Implementation comparisons](architecture-center-coverage.md#implementation-comparisons)

The Maximo and blue-green AKS reviews identify related platform code and name the missing workload steps. Microsoft’s threat-mapping article describes an assessment of an existing environment. It retains its published solution-idea metadata and stable ID in the inventory and counts as guidance. [Defensive assessment worksheet](../security/threat-mapping.md)

Seven relationships were added. Six cover previously unmatched workflows. They include measuring software carbon intensity, peering dual-stack VNets, hosting WordPress on App Service and on AKS, updating Redis from the Cosmos DB change feed, and generating Word documents from indexed passages. The seventh adds per-client model usage monitoring to an existing API Management gateway. The inventory gives the tested scope and remaining deployment requirements for each. All 273 starter folders are registered under 281 stable IDs. [Implementation and verification log](../STARTER_REFRESH_LOG.md) · [Private inventory](architecture-center-inventory.json)

### December 9, 2026 follow-up

At the end of this pass the inventory mapped **45 of the 207 architecture scenarios** to code in both languages. **162 remained open**, including **117** with related code and **45** with no matching starter. The 45 unmatched articles now each have a proposed implementation or acceptance check, linked from their Microsoft title. All 276 starter folders have registered entries under 284 stable IDs. [Unmatched articles and next checks](architecture-center-coverage.md#articles-with-no-matching-starter) · [Existing starter comparisons](architecture-center-coverage.md#implementation-comparisons)

Ten article mappings were added in this pass. Four cover the remaining December articles on Foundry chat, external gateway authentication, model routing and federated Fabric access. The others cover MongoDB Atlas mirroring, read-only NetApp data in Fabric, PostgreSQL cache-aside, direct Azure Quantum jobs, private blue-green AKS releases and a single private Windows VM. The Windows article uses Bastion and NAT and had been incorrectly assessed as a multitier design. Maximo has a tested OpenShift and storage readiness check and remains open for the licensed installation. These are private repository results. [Test evidence](../STARTER_REFRESH_LOG.md) · [December review](quarterly-architecture-center-review.md) · [Maximo readiness](../compute/azure-red-hat-openshift/MAXIMO.md)

The December 9 provenance follow-up checked a second public copy of the MicrosoftDocs repository at its November 17 merge. None of the eleven unresolved URLs appeared in its 1,714 redirects or in the path-specific Git history for the corresponding Markdown and YAML files. The twelve catalog records retain their historical citations and candidate comparisons. The snapshot only establishes what is present in that revision's history. [November upstream redirect snapshot](https://github.com/bsstahl/microsoft-architecture-center/blob/292299f19860e38cc5dad9dd72bf907e91233cda/.openpublishing.redirection.json) · [Historical sources](architecture-center-coverage.md#historical-sources-with-no-verified-replacement)

The private coverage report also links reviewed, revision-pinned Microsoft implementation examples to open scenarios. Each row names the specific file and its scope. The article keeps its existing coverage status until the local starter and its tests establish a match. [Upstream examples](architecture-center-coverage.md#microsoft-implementation-examples-for-open-scenarios)

From the repository root, run the following with Python 3.10 or later.

```sh
python -m pip install PyYAML requests
python scripts/test-architecture-inventory.py
python scripts/reconcile-architecture-inventory.py --report architecture-drift.json
```

Review the report and source changes before running the same reconciliation with `--write` to regenerate the private JSON and Markdown. The catalog workflow defines a weekly private drift report. GitHub Actions was disabled in the private repository during the December 9 review, so this comparison ran locally. It checks additions, absent index entries, moved sources, missing entry files and uncatalogued folders. Incomplete Browse, TOC or official-page fetches fail the check and suppress removal inferences. An article absent from complete indexes still requires a retirement review. Public site mappings have their own review.
