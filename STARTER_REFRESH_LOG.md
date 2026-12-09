# Starter refresh work log

Append one dated entry to this file for each batch, including a blocked or
no-change pass. Keep it short; put durable starter behavior in its README and
unresolved work in the [backlog](BACKLOG.md). Don't record credentials,
subscription identifiers, or other nonpublic environment details.

### Entry format

- **Date / starter / status:** reviewed, refreshed, or blocked.
- **Scope and changes:** exact starter or catalog entry, and files or behavior changed.
- **Evidence:** Terraform and Bicep commands and outcomes separately; tool versions or CI link when run. If not run, say so. Separate locally passed, CI passed, and sandbox deployment.
- **Commit or workflow:** cite the exact result, or say the log is included in the same commit.
- **Remaining gap / next action:** name what still needs doing. Record whether anything was published or deployed.

## 2026-12-08 | Hub-spoke catalog and site reconciliation | Reviewed

- Recorded prior offline verification separately for Terraform and Bicep in the Hub-spoke catalog entry; reviewed the public mapping and recorded gaps for six refreshed starters in [catalog/site-coverage.md](catalog/site-coverage.md).
- The checked-in catalog reader parsed 259 entries after the update. Terraform and Bicep suites were **not rerun** in this catalog-only batch. The entry cites the earlier Terraform mock plans and Bicep compile/structural checks in [1715caca](https://github.com/cterpening/AzureArchitecture/commit/1715cacadfacfd78b9d29451adf89d8ac6e358d4).
- Catalog and coverage notes: [4c3393a](https://github.com/cterpening/AzureArchitecture/commit/4c3393a99818bc46d84945838ffdd5a8641f3a48). No Azure deployment or public site change.
- Next: confirm the catalog evidence against both checked-in suites and report any mismatch before expanding public coverage.

## 2026-12-08 | App Service Landing Zone | Refreshed

- `web-app-service-landing-zone` covers one Linux app on a delegated subnet. In `web/app-service-landing-zone/`, updated the Terraform provider, Key Vault and diagnostics arguments, Bicep site runtime, regression suites, examples, README and architecture notes. Both entry points now select Node.js 24 LTS. Terraform retains its monitoring opt-out, Key Vault grant and identity state move. Updated the private catalog and site-coverage note.
- Locally ran `terraform init -upgrade -backend=false -input=false`, `terraform validate` and `terraform test` with Terraform 1.13.5, AzureRM 4.58.0 and random 3.9.1. Validation and both mock plans passed. Substituting Node.js 22 in a scratch copy failed the runtime assertion. Terraform 1.3.0 also passed init and validate. Terraform 1.11.0 passed both updated mock plans.
- Locally ran `python bicep/tests/validate.py --bicep <executable>` with Python 3.13.14 and Bicep CLI 0.49.2. Template and sample compilation, runtime, default and alternate SKU, identity, subnet and monitoring assertions passed. The old Node.js 18 template failed the new runtime assertion.
- The implementation, tests and this entry ship in the same commit. These are local results. No Azure deployment or public release occurred. Target-region availability, application startup and live state migration remain unverified.
- Landed on private `main` in [be33679](https://github.com/cterpening/AzureArchitecture/commit/be33679e3f20947aaacb0317b383a3c67591f6f8). No GitHub Actions workflow triggered for this commit. A follow-up local `terraform test -var-file=terraform.tfvars.example` also passed both cases.

## 2026-12-08 | Multi-Region Web App | Refreshed

- `web-multi-region-web-app` uses Traffic Manager priority routing and independent regional databases. Updated the Terraform root, app, vault, diagnostics, runtime variable and sample in `web/multi-region-web-app/`, the supported `bicep/main.bicep` and its JSON sample, both test suites, architecture notes and READMEs. The private catalog links to the current Microsoft multi-region App Service guidance and describes the DNS routing variant. Updated the private coverage note and closed the two-starter runtime backlog.
- The two Linux apps and their optional staging slots default to .NET 10. Terraform pins AzureRM 4.58.0, keeps the access-policy model and sets the provider-required 10-minute eviction threshold only when an App Service health path is configured. Existing state was not migrated. The historical split Bicep fragments and Static Web Apps starter were outside the batch.
- Locally ran `terraform init -upgrade -backend=false -input=false`, `terraform validate` and `terraform test` with Terraform 1.13.5, AzureRM 4.58.0 and random 3.9.1. All five mock plans passed, covering the default, runtime override, both feature opt-outs and a null health path. They also passed with the shipped tfvars example and on Terraform 1.7.0. Terraform 1.5.0 passed backend-disabled initialization and validation. Negative controls caught a hard-coded runtime on either resource type and an unconditional eviction threshold with a null path.
- Locally ran `python bicep/tests/validate.py --bicep <executable>` with Python 3.13.14 and Bicep CLI 0.49.2. The compiled regional loops, app and slot runtime expressions, sample runtime, routing, staging condition and parent dependency passed. Negative controls caught the old default/sample, hard-coded runtime expressions and a missing slot dependency.
- The tests and this entry ship in the same commit. No Azure deployment or public release occurred. Runtime availability in both target regions, live upgrade behavior and application/data failover remain unverified. See the backlog for the existing Terraform Key Vault policy conflict.

## 2026-12-08 | Repository-wide local validation and Architecture Center reconciliation

- Reviewed the tracked starters, sample applications, local validation tools, pipelines, documentation and both official English Architecture Center indexes. The [coverage table](catalog/architecture-center-coverage.md) tracks 505 pages, including 208 architecture scenarios with 21 confirmed starter mappings and 187 open mappings. The eight historic catalog sources returning HTTP 404 have reviewed candidate pages and keep their original IDs.
- Corrected Terraform input declarations, duplicate resources, monitoring opt-outs and invalid export targets. Removed fixed credentials from 26 starters, repaired the 91 shipped variable examples and documented state adoption and runtime migrations. Bicep repairs include restored SQL and network security entry points, Key Vault references for sample secrets, supported resource properties and regional AKS version selection.
- Ran Terraform 1.13.5 formatting, backend-disabled initialization, validation and mock plans, Bicep 0.49.2 compilation, ARM structure and parameter checks, .NET builds and xUnit tests, Python tests, local HTTP and browser checks, T-SQL parsing, shell syntax checks and a file/link audit. The [repository audit](catalog/repository-audit.md) records results, rerun commands and outstanding limits. Each language has a machine-readable report. The report distinguishes these local runs from deployment and hosted CI evidence.
- Reviewed the seven AKS mock coverage limits, archived Bicep fragments, diagram replay failures, retired services and unresolved diagnostic categories. The [backlog](BACKLOG.md) and linked reports record outstanding work. This work and its evidence are local commits on `main`. No Azure deployment or publication occurred.

## 2026-12-08 | Serverless API | .NET 11 isolated on Flex Consumption

- Updated `integration/serverless-api` in Terraform, Bicep and the C# application and tests. The implementations select Functions v4, Linux FC1 and the .NET 11 isolated worker. The gateway exposes the six sample operations and uses a secret APIM named value resolved by ARM. The starter README documents separate-state deployment, host-first staging, traffic cutover and rollback for classic installations. Corrected the catalog runtime notes for this starter and the .NET 10 Basic Web Application.
- .NET SDK 11.0.101 published framework-dependent portable and Linux x64 packages. All five xUnit cases passed under runtime 11.0.1. Core Tools 4.17.0 and Azurite 3.38.0 served eight local requests covering all six routes, including 201 and its Location header, 204, and two expected 400 responses. The Windows smoke test used a temporary copy of the published worker configuration to point Core Tools to the isolated SDK installation. Neither package references the local SDK path. NuGet reported no known vulnerabilities in either project's resolved package graph at the time of the check.
- Terraform 1.13.5 passed formatting, backend-disabled initialization, schema validation and four full mock-plan cases with AzureRM 4.58.0 and random 3.9.1. Cases cover default hosting, monitoring opt-out with Cosmos and always-ready HTTP, staging with no gateway routes, and rejection of the old Y1 SKU. Bicep CLI 0.49.2 compiled the template without warnings. The structural suite passed and detected six deliberate regressions across runtime, storage identity, monitoring, routes, policy XML and host-key selection.
- This is a local repository upgrade. An Azure deployment, gateway cutover, platform role propagation, and telemetry ingestion have not been exercised. [Starter guide](integration/serverless-api/README.md)

## 2026-12-08 | Service lifecycle and new deployment eligibility

- Added service-specific eligibility and migration notes to the README and architecture documents for Orbital, IoT Central, both classic CDN and Cosmos DB Synapse Link starters, four classic Redis consumers, both Spring Apps starters, Lab Services, B2C, Cosmos DB for PostgreSQL and Dev Box. Historical resources remain available to readers and existing estates.
- Removed the retired S0 SKU option from Azure Maps. Corrected the phased Blueprints retirement dates and the description of its governance scaffolding. Both Terraform roots passed formatting, backend-disabled initialization, schema validation and both default and monitoring-off mock plans. Both Bicep templates compiled and the Maps ARM parameter allows G2 only. The Blueprints template retained its unused-location advisory. Service eligibility was checked against Microsoft documentation. No subscription deployment occurred.

## 2026-12-08 | Virtual WAN and ExpressRoute/VPN coexistence | Bicep coverage

- Implemented both missing Bicep entry points, documented the billable topology and external branch/circuit prerequisites, and added compiled-template contract tests for the optional ExpressRoute paths, monitoring opt-out, gateway dependencies and the secure VPN key. Both tests passed under Bicep 0.49.2. Terraform 1.13.5 verified formatting, backend-disabled initialization, schema validation and local mock plans in both existing Terraform roots. Azure routing, service provisioning and cutover were not exercised.

## 2026-12-08 | Synapse Spark 3.5

- Both Terraform Spark pools now explicitly select 3.5 with AzureRM 4.58. The optional dedicated SQL pool keeps its existing GRS storage default. The end-to-end Bicep template also selects 3.5. The ETL Bicep starter provisions the workspace without a pool. Both READMEs describe notebook and dependency validation before moving production workloads.
- Terraform 1.13.5 passed formatting, backend-disabled initialization, schema validation and four provider-mocked plans across the two roots. Bicep CLI 0.49.2 compiled the end-to-end template and the compiled Spark resource declared 3.5. Live notebooks, libraries and persisted jobs require workload-specific tests.

## 2026-12-08 | Node and .NET host upgrades

- Updated eight Node.js 18 starters, the Static Web Apps sample, the Azure DevOps starter app and slot, and two App Service reliability Bicep templates. Node 22 is used on classic Linux Consumption and the managed Static Web Apps API. The newer App Service/Functions Premium Node targets use 24. App Service .NET targets use supported .NET 10 LTS.
- Sixteen starter-specific Terraform mock plans covered defaults and variations. The hosted runtime checker compiled and checked ten Bicep templates and the managed API configuration. Inspected the merged Redis/B2C lifecycle notes. Azure-hosted application startup remains workload-specific.

## 2026-12-08 | Compute images and Flex host defaults

- Updated the CycleCloud controller and zonal scale-set defaults to Canonical Ubuntu Server 24.04 Gen2. The Intel SGX DCsv3 starter uses Microsoft's documented Ubuntu Server 22.04 Gen2 platform and documents enclave prerequisites. Both IaC implementations were changed together. Three Terraform roots passed backend-disabled initialization, schema validation and mock plans; all three Bicep templates compiled and their image references matched. No VMs were replaced.
- The separate Functions Flex Consumption starter now has an FC1-compatible Function app, .NET 11 isolated, a private release container, managed identity, host storage permissions and a monitoring opt-out. The Terraform default and opt-out mock plans and Bicep structural assertions passed.

## 2026-12-08 | Architecture Center, model Rev C and Python clients

- Reviewed all 187 outstanding scenario relationships, with individual evidence for seven implementation subsets, 123 related starters and 57 articles without a match. Registered 18 existing folders and recorded the original links or local commit evidence without guessing at missing provenance. Checked 505 English articles and reviewed the quarterly changelog. Eight reconciliation tests passed.
- Reviewed model lifecycle, availability and replacement candidates early. Updated all 12 affected starter histories, corrected retired model overrides in three Terraform samples and one Bicep sample, and aligned vector-index examples. The chat Bicep guide now identifies its actual resource-group-only scope. Preserve deployment boundaries until the region, model, quota and test workload are agreed.
- Updated six pinned chat libraries and the Event Hubs Python library. The chat worker defaults to the Azure v1 API and retains its explicit dated-endpoint path. Eight Python cases passed across the two affected examples, including HTTP requests through the real SDK to a local server. Pip dependency checks passed. All 91 Terraform examples passed input plans. All four affected Terraform model roots validated; three passed full mock plans and the AKS example passed its two documented targeted plans. The compiled chat Bicep model parameter defaults matched the shipped sample. Tests did not call Azure AI.

## 2026-12-08 | Event workers, Logic Apps and Batch

- The Event Hubs Premium package and host now use the .NET 10 isolated worker. Both Event Grid and Service Bus workers in the event-driven starter publish independently on .NET 11 Flex Consumption. Local builds verified the generated Event Grid and Service Bus bindings. Terraform and Bicep tests covered release storage, identity and staged subscriptions. The starter READMEs describe the cutover order and plan billing.
- Both Windows Logic Apps starters use the deployed `dotnet` workflow worker and preserve the documented Node host setting. Four Terraform mock plans and both compiled Bicep host contracts passed. Inline workflow actions require testing in the destination environment.
- The Batch example uses v16 for clients, job/task creation and streamed task output. Its local HTTP transport tests exercise the actual SDK. The complete Python run passed 37 tests plus 26 subtests with the Bicep CLI enabled. Azure Batch's authentication library emitted 16 datetime deprecation warnings.

## 2026-12-08 | Diagnostic settings

- Investigated all 36 declarations, changed 31 Terraform starters, and added six synthetic category plans and five compiled ARM regression checks. Twenty settings have service-specific documentation supporting their outcome, 13 consult the target at deployment, and three await read-only category output from a representative resource. [Review by ARM resource type](catalog/diagnostic-category-review.md)

## 2026-12-08 | Classic CDN and deployment image follow-up

- The shared Front Door Standard starter supports a new storage website, public media for Static Web Apps, or an existing origin. Both classic starters document side-by-side previews and migration. Ten mock plans passed across three Terraform roots and the compiled ARM tests checked route paths, origin host headers and optional resources. Custom domain validation, DNS switching and traffic remain operational steps.
- Changed AVD session hosts from Windows 11 Enterprise multi-session 23H2 to 25H2. Corrected the classic Premium Redis Bicep engine to 6 and removed a conflicting Node 18 setting from the Front Door WAF Linux origin app. Terraform default and opt-out cases and the compiled host/OS tests passed. Updated the hybrid network VM CLI example, retired-service adoption instructions and outdated model dates.

## 2026-12-08 | File Sync and cross-region AKS

- File Sync Bicep now supports the staged Storage Sync identity, RBAC and the cloud endpoint that binds the share. Compiled tests checked the exact share and sync group. An intentionally miswired share failed the check.
- Cross-region AKS Bicep now supports opt-in regional clusters, kubelet pull grants and optional endpoint routing. Terraform now gives the two resource groups distinct names, grants registry access and can route to the same two supplied ingress hostnames. The existing-state migration procedure covers duplicate group references and potential cluster replacement. Four full Terraform mock plans, two registry authorization-mode tests, the Bicep parameter file and compiled ARM tests passed. Workload deployment, DNS and regional failover remain environment-specific.

## 2026-12-08 | Event Grid subscription inputs and AKS test boundaries

- The API Management fanout starter no longer submits illustrative webhook URLs to Event Grid. Terraform and Bicep enable zero, one or both stable subscriptions from externally supplied HTTPS endpoints. Its README explains adoption of existing subscriptions, endpoint validation and the publishing policy that an application owner must supply. Five Terraform mock plans and compiled Bicep cases passed. [Fanout starter](integration/apim-event-grid-fanout/README.md)
- Six AKS starters use Azure-generated kubelet identity collections that Terraform 1.13.5 and AzureRM 3.117.1 cannot populate through native mock overrides. Eighteen fixture trials demonstrated the difference between replacing the top-level ID and populating the nested identity. All 12 targeted default and monitoring-off plans passed. [Per-root coverage and exclusions](catalog/terraform-audit.json)

## 2026-12-08 | Integrated validation

- Published the Event Grid and Service Bus .NET 11 workers and the Event Hubs .NET 10 worker, rebuilt the basic web app and reran the five Serverless API xUnit tests. With Functions Core Tools 4.17.0 and Azurite 3.38.0, the Event Grid README's OrderCreated request returned HTTP 202. The local worker logged the test order ID, customer, amount and successful completion.
- The AKS Bicep parameter sample exposed a false positive in the repository checker. The compiler accepts an omitted nullable object, which ARM expresses using a local type reference. The checker now resolves that definition for sample values and distinguishes nullable and required inputs. Regression tests cover an omitted object, explicit null, a wrong type, a required value and a cyclic type reference. The complete application and tooling run passed 38 tests plus 29 subtests.

## 2026-12-08 | Six language gaps and both dated reviews

- Added Bicep for [VM backup](disaster-recovery/backup-policy-vms/README.md), [Document Intelligence](ai-ml/document-intelligence-pipeline/README.md) and [health endpoints](reliability/health-endpoint-monitoring/README.md). The [chat Bicep starter](ai-ml/azure-openai-chat-baseline/bicep/README.md) supports a private workload and preserves the original resource-group-only sample. Local evaluations exercised opt-in resources, ingress, role assignments and monitoring.
- Added Terraform for [SQL Database security](database/sql-database-security-module/README.md) and [network security](networking/network-security-module/README.md). All 311 active Bicep files compiled and 26 starter suites passed. The 270-root integrated Terraform audit recorded 572 passing mock-plan cases across 269 starters and validated all 93 example inputs. The network comparison covered each of 22 security rules under two configurations. The SQL example checker now tests ephemeral inputs without exposing them in plan outputs.
- Three [Azure Monitor starters](catalog/diagnostic-category-review.md) require explicit categories checked against the resource. Twelve synthetic discovery scenarios across five starters passed. Existing exports require the current category set when adopting the change.
- The [early regional model review](ai-ml/MODEL_INVENTORY.md) covered East US and East US 2. The chat tests exercised the unchanged GPT-4o alias with two model request formats, managed identity search configuration and closed public ingress when private networking is selected. Quota, quality, end-to-end latency and cost require a representative live workload.
- Recovered the missing [source attributions](catalog/starter-provenance-review.json) using the introducing revisions and assessments. Completed the [December changelog review](catalog/quarterly-architecture-center-review.md) through December 8. The next observations fall at December quarter close and March 29 respectively. No Azure resources were deployed.
- Final local verification passed 40 Python tests and 33 subtests, ten inventory fixtures, the public export fixtures and five .NET 11 xUnit tests. The tracked-file scan found zero parse errors or unresolved local links across 5,494 files. Seven historical Bicep fragments still fail standalone compilation. [Repository audit](catalog/repository-audit.md)

## 2026-12-09 | Architecture scenarios previously without a matching starter

| Article and starter | Tested scope and limits |
| --- | --- |
| [Software Carbon Intensity](compute/functions-flex-consumption/examples/carbon-intensity/README.md) | The optional ADLS lake and .NET 11 measurement function passed three Terraform mock plans, the Bicep compile/parameter checks and three xUnit tests. The local Functions host and Azurite verified raw and scored blobs, identical replays, conflict rejection, recovery after the raw write, invalid input and the payload limit. Source-system measurement and Power BI remain external. |
| [IPv6 hub and spoke](networking/ipv6-dual-stack/README.md) | Three Terraform mock plans and three Bicep snapshots covered dual-stack peering, optional private probes and diagnostics. A self-peering mutation failed as expected. Two socket tests cover SSH banner fragmentation, early close and connection failure. Live packet routing still needs a target network. |
| [WordPress on App Service](web/wordpress-app-service/README.md) | Three Terraform plans and four Bicep and database-bootstrap tests passed. The bootstrap credential sample compiled as an ARM Key Vault reference. Microsoft Container Registry returned a Linux/amd64 manifest for the pinned build. The pinned image completed local first boot over TLS, authenticated the owner and retained a post after restart. Private Azure DNS, Key Vault references and optional Front Door approval need environment verification. |
| [Cosmos DB change feed to Azure Managed Redis](database/event-driven-redis-cosmos/README.md) | Two Terraform plans, two Bicep snapshots and twelve Python 3.12 tests passed. The tests exercised version ordering, expiration, soft deletes, signed caller tokens, the actual Redis Lua script and failure replay, including the SDK’s token-acquisition error in `4d7ac04f`. Production role propagation, change-feed checkpoints and Redis reachability require an Azure environment. |

The [unmatched article list](catalog/architecture-center-coverage.md#articles-with-no-matching-starter) is generated directly from scenario decisions. Each new mapping has its own verification revision, test paths and remaining architecture scope. The December 9 live English Browse and TOC comparison found no added, moved or removed pages.

## 2026-12-09 | WordPress on AKS, grounded Word generation and gateway usage monitoring

| Article and local implementation | Local evidence and remaining checks |
| --- | --- |
| [WordPress on AKS](web/wordpress-aks/README.md), `a062873b` | Three Terraform plans, two Bicep snapshots, five Kubernetes manifest tests and two PHP syntax checks passed. The manifests cover shared uploads, workload identity, Key Vault integration and optional ingress and autoscaling. The pinned image completed its initial and repeated installer runs with a local TLS-enabled MySQL 8.4 instance and retained a post after restart. Validate CSI mounts, private connectivity and ingress on the target cluster. |
| [Generate Word documents from indexed passages](ai-ml/azure-openai-chat-baseline/DOCUMENT_GENERATION.md), `da2e6659` | Four Terraform plans, four Bicep contract tests and nine Python application tests exercised enabled and disabled export, signed local requests, citation checks, replay and storage failures. The real Search, OpenAI and Blob SDKs used loopback endpoints. A generated document opened in Word and rendered on one page. The caller registration, real corpus, model quality and data retention remain environment-specific. |
| [Monitor model usage through API Management](ai-ml/openai-apim-gateway/README.md), `5da56e36` | Three Terraform plans, three Bicep snapshots and a malformed-policy negative control passed. Kusto.Language 12.4.1 resolved both saved queries against the published table columns. Request and response content capture defaults to off. Validate actual usage attribution and retention with representative gateway traffic. |

WordPress first-boot fixes and private-routing documentation landed in `e8058a23`. The [repeatable Docker smoke test](web/wordpress-app-service/tests/smoke_wordpress.py) for both hosting options landed in `f77bb127`. Local infrastructure checks used Terraform 1.13.5 and Bicep 0.49.2. Source mappings and test paths appear in the [scenario reviews](catalog/architecture-scenario-reviews.json). The complete [list of 48 unmatched articles](catalog/architecture-center-coverage.md#articles-with-no-matching-starter) reflects a second review that identified existing platform code for Maximo and blue-green AKS. [Threat mapping](security/threat-mapping.md) is a documented assessment exercise. Overall, 35 of 207 deployable scenarios now have a starter relationship and 172 remain open. The final repository checks passed 586 Terraform mock-plan cases, 98 example input plans and 31 Bicep suites. The tracked-file scan found zero unresolved local links or parse errors across 5,592 files. The private repository had no push-triggered workflow run for these changes. No Azure deployment or public site release occurred.
