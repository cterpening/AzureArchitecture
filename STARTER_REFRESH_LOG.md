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

## 2026-12-09 | December Architecture Center implementations and additional backlog work

The table records local results at the private implementation revisions. Terraform 1.13.5 used backend-disabled initialization and provider mocks. Bicep CLI 0.49.2 compiled each entry point and its checked-in test suites exercised the deployment contracts.

| Article | Implementation revision and local checks | Target-environment acceptance |
| --- | --- | --- |
| [External gateway authentication](ai-ml/openai-apim-gateway/EXTERNAL_AUTH.md) | `1240ec1b`. Five Terraform scenarios, four Bicep snapshots, an invalid-policy check and three caller tests covered external-tenant app-only access and gateway-to-model identity. | Confirm the external app role, allowed callers and managed identity on the target gateway. |
| [MongoDB Atlas to Fabric](compute/azure-container-apps-jobs/examples/atlas-mirror/README.md) | `ba6d9ba8`. Three Terraform and three Bicep checks exercised the scheduled job and secure input. Eight tests used a real MongoDB replica set, Azurite and Parquet files to exercise initial copy, concurrent changes, crash recovery and conflicting writes. | Confirm Atlas permissions and post-image retention, OneLake writes and mirrored Delta contents on a dedicated collection. |
| [Federated Fabric access](data/microsoft-fabric-analytics/README.md) | `497c10d1`. Four Terraform plans, Bicep snapshots and a firewall negative control covered producer permissions and trusted workspace access. Six HTTP tests exercised the shortcut contract and safe retries. | Prove reads by the intended workspace and denial for an unauthorized consumer. |
| [Gateway model routing](ai-ml/openai-apim-gateway/README.md) | `71cf5487`. Eight Terraform scenarios, six Bicep snapshots, six C# policy-expression cases and three caller tests exercised staged routing and rollback through a stable deployment alias. | Confirm both deployments, quota and candidate subscription in the target APIM instance. |
| [Basic Foundry chat](ai-ml/basic-foundry-chat/README.md) | `06af8710`. Three Terraform and three Bicep cases plus seven application tests exercised hosted Responses, Search grounding and per-user conversations. The chat and agent Linux images built locally. | Verify the permitted Search corpus, hosted-agent permissions, model capacity and response quality. |
| [NetApp Files to Fabric](storage/azure-netapp-files/OBJECT_ACCESS.md) | `2d144242`. Three Terraform plans, the compiled Bicep gate and read-only bucket snapshot, and a writable-bucket negative control passed. The shared client passed nine HTTP tests, including gateway restrictions, preview, create, replay and conflicting targets. | Populate the NFS export, validate the certificate and gateway connection, and compare actual lakehouse rows with the producer’s file. |
| [Direct classical integration with Azure Quantum](compute/quantum-classical-integration/README.md) | `685897d7`. Three Terraform mock plans, two Bicep snapshots, a negative shared-key check and seven tests with Microsoft QDK and the real Azure Quantum SDK passed. The tests simulated both circuits and exercised job submission, replay, status and result handling. | Confirm the IonQ offering, terms, quota, role propagation and actual job results. The separate HPC orchestration variant remains open. |
| [Cache-aside with Redis and PostgreSQL](database/cache-aside-redis-postgresql/README.md) | `b3313d8f`. Three Terraform plans, three Bicep cases, four API/unit cases and six integration tests with Redis 8.12.2 and PostgreSQL 17.12 passed. The tests covered TTL, isolation, concurrent writes, outage, rollback and replay. | Validate managed identities, DNS, failover, acceptable staleness and outbox replay frequency. |
| [Blue-green AKS releases](disaster-recovery/aks-cross-region/BLUE_GREEN.md) | `990ac916`. Eight native Terraform scenarios and two registry role fixtures, four Bicep deployment scenarios and an invalid-alias case, and three unit tests passed. Two local Kubernetes clusters (1.35.8 and 1.36.4) served blue, green and blue again and rejected wrong release identities and TLS names. | Verify both Azure ingress paths, private DNS propagation, application data compatibility and rollback timing. |

The Atlas follow-up in `3dc6ad5a` rejects sharded and standalone endpoints before it creates or resumes a checkpoint. All nine worker tests passed with the replica set and Azurite, including four rejected-topology subcases. MongoDB permits duplicate ObjectIds across shards for some shard keys. The restricted topology preserves the key uniqueness used by the Fabric target.

The [Maximo foundation](compute/azure-red-hat-openshift/MAXIMO.md) in `d70dc99f` corrects the Azure Red Hat OpenShift network range and control-plane subnet policy, accepts workload-specific worker sizing, and adds an offline readiness check for the cluster and its claimed storage. Eight Terraform cases, two Bicep snapshots and four CLI tests passed. Existing clusters need an operator-reviewed migration plan for network or machine-set changes. A licensed MAS installation, identity integration, database, actual storage I/O and recovery rehearsal remain open.

The [single Windows VM](networking/nat-gateway-secure-egress/WINDOWS_VM.md) in `3003444c` adds a private Windows Server 2025 VM to the existing NAT and Bastion network. Seven Terraform plans passed, including the original flow-log cases. Three Bicep tests covered four deployment scenarios. The tests check restricted RDP, identity, trusted launch, diagnostics, managed storage and invalid credentials. The Bicep subnet default now supports new Bastion deployments. Verify guest disk initialization, actual egress and management access in Azure.

The [NetApp export update](storage/azure-netapp-files/OBJECT_ACCESS.md) in `7d5e5930` adds an explicit NFS producer scope before the object endpoint is enabled. Eight Terraform scenarios and three Bicep deployment snapshots passed. Negative checks reject an unrestricted export or retained root privilege at publication. Operators with an existing volume should inventory clients before changing its export policy.

The [cache-aside credential recovery](database/cache-aside-redis-postgresql/README.md) in `dc43265b` handles the Redis Entra provider’s token acquisition, renewal and response-format exceptions. The API falls back to PostgreSQL during a cache read or fill failure and preserves pending invalidations after a committed write. The four API/unit tests and nine integration tests passed with the two real data services. The three Terraform plans and three Bicep cases passed again.

The private Windows VM’s monitored profile now sends Bastion session audit events to Log Analytics in `bfbd5d46`. Four Bicep tests, including five deployment scenarios, cover the session logs, monitoring opt-out and storage names. The Terraform assertions exercise the same audit category. The repo-wide CAF source scan covers this setting and its workload gate.

The [Windows VM adoption procedure](networking/nat-gateway-secure-egress/WINDOWS_VM.md) in `1e25050e` moves the starter to Terraform 1.7 or later. Fresh deployments use the regional Network Watcher only when an existing legacy flow log needs it. Eight mock plans passed. A two-stage migration test verified the former managed watcher leaves Terraform state with a `forget` action and stays in Azure. The [Quantum client](compute/quantum-classical-integration/README.md) in `c4bc9f9a` explicitly compiles for the IonQ Base target profile. All seven QDK/SDK tests passed, including a check of the actual QIR bytes uploaded by both parity variants. Live provider execution remains open.

Repository-wide verification on December 9 covered 277 Terraform roots, 621 passing mock-plan cases and 103 passing example-input plans. The checker reused unchanged inputs by hash. Six AKS roots retain targeted mock coverage and one mission-critical starter uses targeted plans. The final Bicep audit compiled 338 active files and passed all 39 suites. Seven archived split fragments retain their documented standalone failures. The repository file scan covered 5,708 tracked files with zero parse errors or unresolved local-file links. All 276 starters passed the CAF checks. The general Python suite passed 45 tests and 33 subtests. The inventory’s 12 fixtures and the site export checks passed. The Serverless API and carbon scoring suites passed five and three xUnit tests respectively with .NET SDK 11.0.101. Both Functions builds emitted AZFW0108 and restored their extension projects during build. The basic web application built with .NET SDK 10.0.405 without warnings. These were local runs. The private repository showed no push-triggered CI run for this batch. The 12 historical source-link records and target-tenant acceptance checks remain in the [backlog](BACKLOG.md). No Azure resources were deployed and the public site was unchanged.

## 2026-12-09 | Classification, email forms, APIOps and per-entity forecasting

| Article workflow | Private revision and local evidence | Live acceptance |
| --- | --- | --- |
| [Durable document classification](compute/functions-durable/examples/classification/README.md) | `ca716951`. Three Terraform plans, three Bicep checks and seven application tests passed. The tests covered immutable input reads in Azurite, asynchronous classification, page validation, review routing and replay-safe metadata. | Train or nominate the classifier and verify Service Bus delivery, classification quality and Cosmos permissions. |
| [Emailed PDF forms](ai-ml/document-intelligence-pipeline/PDF_MAIL.md) | `a0643633`. Four Terraform plans, four Bicep snapshots and eight application tests passed using Azurite and the real Document Intelligence SDK with local transport. Staged Outlook intake and page-level recovery are included. | Authorize the mailbox connection, verify sender policy and validate recognition and Cosmos indexing with permitted documents. |
| [APIM configuration promotion](devops/cicd-pipeline-azure-devops/examples/apiops/README.md) | `afca2982`. Six Terraform plans, Bicep gating and RBAC snapshots, and six tests of Microsoft's APIOps CLI 1.0.5 exercised extraction, review, target overrides, preview, publish and gateway probes. | Verify live service connections, approvals, APIM role propagation and gateway responses. |
| [Next-order forecasting and many-model batch scoring](ai-ml/aml-batch-inference/examples/order-forecast/README.md) | `19a31c30`. Three Terraform plans, compiled Bicep and evaluated per-container grants, and eight Python tests passed. The Azure ML SDK loaded both jobs. Two independent models predicted held-out quantities 12 and 25 on the synthetic fixture. Registry contracts and model routing covered replay and cold starts. | Verify managed-identity data access, actual job and registry execution, compute sizing and out-of-sample performance on permitted order data. |

These private mappings cover the implemented workflow within each source article. The forecasts use processes on one compute node. The classifiers, queries and API calls used fixtures or local emulators during testing.

## December 9 follow-up on governance, search, messaging and networking

| Work | Local evidence on private main | Acceptance still requiring a target |
| --- | --- | --- |
| [Azure Sandbox](governance/azure-sandbox/README.md) and [single Linux VM](governance/azure-sandbox/README.md#single-linux-vm-with-outbound-access) | `8e13f070`, `b0909db0`. Eleven Terraform mock plans and ten Bicep scenarios checked peering, Bastion-only SSH, resource-scoped roles, private NIC, dedicated NAT and managed disk. | Verify live SSH, outbound address, guest disk handling and recovery. |
| [Governance Visualizer](governance/management-groups/examples/visualizer/README.md) and [subscription vending](governance/enterprise-scale-landing-zone/examples/subscription-vending/README.md) | `6c454a45`, `9184eeff`. The Visualizer rendered real reports from local ARM fixtures. Vending tested create and adopt requests with Terraform plans and evaluated the published AVM 0.8.0. Both automation workflows passed actionlint. | Tenant identity permissions, protected environments and billing authorization. |
| [Post-call analytics and cited conversations](ai-ml/basic-foundry-chat/conversation/README.md) | `df5a9ee7`. Seven Terraform plans, five Bicep tests, five local application tests, and a Linux container CLI smoke test covered structured call results, hybrid retrieval, timestamped citations and replay. | Representative audio, retention, customer authorization, regional models and output quality. |
| [Search image enrichment](ai-ml/ai-search-vector-rag/image-serving/README.md) and [Blob and Table metadata](ai-ml/ai-search-vector-rag/metadata/README.md) | `d5ef41f2`, `3b4814a0`. Ten application tests used the production Search SDK with loopback responses and Azurite. The enabled modes have Terraform plans and Bicep snapshots. | Check managed extraction, incremental indexing, access and citation quality on a permitted service. |
| [Transactional outbox](data/cosmos-db-serverless/OUTBOX.md) | `21907296`. Six Terraform plans, four Bicep scenarios and nine application tests passed. The Cosmos emulator demonstrated batch rollback, conflicting writes, change-feed reads and idempotent projections. Service Bus SDK messages carried stable IDs and sessions. | Functions trigger checkpointing, real broker settlement, IAM propagation and recovery after the deduplication window. |
| [Split DNS](networking/dns-private-resolver/examples/split-dns/README.md) and [JMeter device telemetry](devops/azure-load-testing-new/examples/event-hubs/README.md) | `ee5adc90`, `31719ed9`. Native Terraform and Bicep tests checked DNS records and sender scope. Two loopback DNS servers verified the different answers. Apache JMeter 5.6.3 ran the Java sampler with two accepted device events and an injected 503. | Public DNS delegation, private connectivity, hosted identity and actual load-test metrics. |
| [Logic Apps inline JavaScript](integration/logic-apps-standard/examples/inline-order/README.md) | `8c2f134b`. Real Standard workflow hosts with Azurite passed all 15 checks on Node 18.20.8 and 22.24.0. Node 24.18.1 failed worker startup on the bundled in-process host. | Retain Windows site settings until representative deployed workflows pass in a separate app. |
| [Document-export role correction](ai-ml/azure-openai-chat-baseline/DOCUMENT_GENERATION.md) and [diagnostic-setting inputs](catalog/diagnostic-category-review.md) | `8103799e`, `20ab3d83`. A compiled ARM regression failed on the old resource-group-level grant and passed at container scope. Five converter tests accepted complete supported category exports and rejected invalid selections. | Review prior role assignments with the owner. Supply actual diagnostic categories before adopting an existing export. |

The private inventory pins implementation files from 17 Microsoft-linked upstream projects. A new test verifies that the open-scenario table excludes examples once local starter evidence is available. Every open architecture now names its next implementation or acceptance check. Two public historical snapshots yielded no confirmed successors for the eleven distinct missing source URLs. [Article coverage](catalog/architecture-center-coverage.md) · [Source provenance](catalog/site-coverage.md)

## December 9 file transfer, replication, training and AKS delivery

- `dd86f9a6` implements binary mainframe archive/restore and fixed-length record replication. Seven Python cases exercised actual OpenSSH and Azure Blob SDK calls to Azurite, including a byte-identical return over SFTP, packed decimals, restart and rejection of conflicting destinations. Three Terraform plans and three Bicep scenarios checked separation from the general lifecycle account. A real source dataset, approved retention and an application-level restore remain operator checks. [Transfer guide](storage/storage-lifecycle-mgmt/examples/mainframe/README.md)
- `9525a348` adds verified expiry to a two-region Table archive. Five actual Cosmos/Azurite integration cases covered partial replication, source changes and restart. Eleven Terraform plans, the Bicep suite, seven archive tests and nine outbox regressions passed. Confirm actual regional and identity behavior before enabling removal of source records. [Archive guide](data/cosmos-db-serverless/ARCHIVE.md)
- `065c186d` adds a custom Document Intelligence training, held-out evaluation and promotion path. Five SDK tests, three Terraform plans and three Bicep snapshots passed. Model quality and hosted execution depend on the target service and representative documents. [Model guide](ai-ml/ai-document-intelligence/CUSTOM_MODELS.md)
- `f8234c32` tested Flux reconciliation, promotion, drift repair and Git rollback in two namespaces. `6a17975d` tested a separate push pipeline, promoted image digests across two registries, and confirmed automatic rollback after a real readiness failure. Both workflows have native infrastructure checks. Hosted Azure DevOps, cluster access and tenant approvals remain live checks. [GitOps](compute/aks-baseline/examples/gitops/README.md) · [Azure Pipelines](devops/cicd-pipeline-azure-devops/examples/aks-release/README.md)

## 2026-12-09 | Health Data Services and Resource Graph | Refreshed

Both shared-query entry points now target the published Resource Graph API. The health starter uses the documented workspace naming rule, builds the FHIR audience and output from the deployed names, and configures the bulk export account and account-scoped role. Both Terraform roots passed formatting, backend-disabled initialization, validation and two full mock plans apiece. Bicep 0.49.2 compiled both starters and evaluated short and long FHIR name fixtures. The explicit short-name Terraform plan exposed the previously invalid workspace separators. Verify client token acquisition, the capability statement and a synthetic export on an authorized target. No Azure deployment ran. The changes and this entry share a commit.

## 2026-12-09 | Write-through cache and media observability | Refreshed

The [SQL and Managed Redis starter](database/write-through-redis-sql/README.md) at `fb0da499` passed three Terraform plans, two Bicep snapshots and an invalid administrator fixture. Ten application tests covered cache publication and recovery, including six with Redis and a Babelfish TDS server. Microsoft ScriptDom parsed 12 batches. A native SQL Server engine and Azure identity grants remain to be verified.

The [Fabric media starter](data/fabric-real-time-analytics/MEDIA_OBSERVABILITY.md) at `9bcff58b` passed two Terraform plans, two Bicep snapshots and four runtime tests. The Kusto emulator applied the update policy and evaluated the dashboard and alert queries. In the synthetic degraded cohort 40% of sessions experienced rebuffering, a duplicate counted once and the next window cleared the alert. The dashboard passed schema v74 validation. Workspace publication and alert delivery need a target. Both entries record local checks only.

## 2026-12-09 | Azure Migrate | Refreshed

The migration project now points to its utility storage account in both languages. The tag extension targets the project and retains supplied owner tags. Two Terraform mock plans passed with AzureRM 3.117.1. Bicep 0.49.2 compiled the project without warnings and verified the storage ID, tag scope and merged tags in an evaluated snapshot. Verify discovery with a registered appliance and real project before adoption. No migration or deployment ran.

## 2026-12-09 | Shared Moodle, deployment safeguards and monitoring | Refreshed

The [Moodle starter](web/moodle-netapp-files/README.md) at `526d0ea9` passed four Terraform plans and three Bicep snapshots. Two Moodle 5.3.2 nodes and MySQL 8.4 exercised a course upload and retrieval through different nodes on shared local storage. Azure NetApp Files mounts, VM identity and Application Gateway health still need a target deployment.

The CI/CD change at `4827ad75` guards two conditional ARM references. The Dapr change at `b70e13b6` fixes an undersized registry and overlength vault name and preserves previously valid names in five Bicep snapshots. Azure Migrate at `fe93ce9e` adds opt-in read, write and delete logging on its utility Blob service. The two mock plans and evaluated ARM snapshot passed. Private DNS metric and query-log documentation was reviewed for the new split-DNS record types. [Migrate](hybrid/azure-migrate/README.md) · [Azure DNS monitoring](https://learn.microsoft.com/en-us/azure/dns/monitor-dns-reference)

## 2026-12-09 | Arc data services | Refreshed

The [controller starter](hybrid/arc-data-services/README.md) uses a registered custom location, a matching data extension profile and the stable 2026-01-01 API. The upgrade guide covers adopting the existing resource group. Seven Terraform plans, six Python tests, a Bicep parameter build, two accepted snapshots and two rejected fixtures passed. Both entry points also accepted the AKS Premium profile from Microsoft’s arcdata 1.5.44 distribution. Verify scheduling, volume provisioning and telemetry with the target cluster. No Azure deployment ran.

The Moodle follow-up at `dd5f1b66` passed five Terraform plans and four Bicep cases, including scoped MySQL metrics, six CAF tags and caller overrides. Serving the uploaded file after the original node stopped, the failed TLS hostname check and the missing-mount boot check passed on the local stack. All 279 starters passed the CAF source checks.

## 2026-12-09 | Azure Sandbox provider upgrade | Refreshed

The sandbox now pins AzureRM 5.16.0. Terraform 1.13.5 passed formatting, backend-disabled initialization, validation and all eleven existing mock plans with the official provider binary. The [sandbox guide](governance/azure-sandbox/README.md) records provider registration and existing-state review. The actual subscription and state were outside this check.

## 2026-12-09 | Databricks stream processing and Delta ETL | Refreshed

Two [article mappings](catalog/architecture-center-coverage.md#implementation-comparisons) now use the tested Spark workflow at `55330da3`. Four Terraform plans, four Bicep cases and three Jobs registration tests passed. Four local streaming runs recovered checkpoints and processed 16 raw events into three distinct trips. Two repeated Cosmos emulator publications retained three documents. Stale and out-of-window inputs and an allowed late counterpart were exercised. The Delta starter now accepts an explicit application data identity in place of grants to an internal workspace encryption identity. Review the [Delta starter identity migration](data/databricks-delta-lake/README.md) and [hosted job instructions](data/databricks-delta-lake/taxi-stream/README.md) before adoption. No cloud job ran.

## 2026-12-09 | Provider migrations and AKS mock replay | Refreshed

The Resource Graph shared query passes its two native mock plans with AzureRM 3.117.1, 4.58.0 and 5.16.0. Its existing Bicep compiled and two snapshots verified the KQL and naming. The Entra starter passed two full mock plans with AzureAD 3.10.0 and its existing AzureRM 3.117.1 provider. The Data Factory diagnostic setting passed two plans on both AzureRM 4.58.0 and 5.16.0. The existing 4.x production constraint stays in place for that starter. Verify real state and provider registrations before upgrading an existing installation. [Provider assessment](catalog/terraform-provider-review.md)

Terraform CLI 1.17.3 was verified against HashiCorp’s published Windows checksum and used to repeat the six AKS mock failures with the same AzureRM provider. Formatting, initialization, schema validation and all twelve targeted plans passed. The full plans still failed on the empty Azure-generated identity or AKS-related nested collections. The primary audit uses Terraform 1.13.5 for comparison with earlier checks.

## 2026-12-09 | Final local repository audit and policy scope

In the Entra starter, both infrastructure formats now assign the tag Deny only to the starter resource group. Two compiled Bicep snapshots verified the full assignment and definition IDs. Two Terraform mock plans passed on the baseline and on the current candidate providers. An earlier subscription assignment requires separate review before adoption. The SQL Basic metric in the basic web application passed three Terraform plans with AzureRM 4.58.0 and 5.16.0. [Policy and adoption guide](security/pim-conditional-access/README.md) · [SQL monitoring test](web/basic-web-application/terraform/tests/basic-web.tftest.hcl)

All 283 checked-in Terraform roots passed formatting, initialization and schema validation. The audit counted 676 passing mock-plan cases and verified all input fingerprints. Six AKS roots have partial coverage. Bicep compiled 377 active files and passed 59 starter suites. The 106 Terraform example inputs and all 279 CAF scans passed. The combined Python suite passed 59 tests and 45 subtests. The file checker examined 6,040 tracked files with zero parse errors or unresolved local links. [Full audit and local commands](catalog/repository-audit.md)

The private article inventory covers 505 English pages, including 72 of 206 architecture scenarios with verified starter relationships and 134 open scenarios. The [active backlog](BACKLOG.md) links each open article to a concrete next check and records the inputs needed for live acceptance. GitHub Actions was disabled. These results and the updated reports ship in the same private commit. No Azure deployment or public release took place.

The Terraform audit and provider comparison now handle long Windows paths during temporary directory cleanup. The subscription-vending root reproduced the 268-character path and passed its baseline suite. A deliberately invalid configuration returned its original validation error even when cleanup was forced to fail. Three added tests also cover bounded retry and a persistent cleanup error. A fresh run of all 283 roots using the corrected checker produced the same 676 passing mock cases, the same six partial AKS results and a complete aggregate report. [Audit regressions](scripts/tests/test_terraform_audit_cleanup.py)

## 2026-12-09 | Stream Analytics diagnostic metrics

The Stream Analytics starter pins AzureRM 5.16.0 and uses `enabled_metric` to export `AllMetrics`. Its two mock plans check the default log and metric categories and the monitoring opt-out. The README covers upgrades from deployed 3.x configurations. [Starter and upgrade notes](data/stream-analytics/README.md) · [Monitoring tests](data/stream-analytics/terraform/tests/monitoring.tftest.hcl)

With Terraform 1.13.5, the single-root `scripts/audit-terraform.py` run passed formatting, backend-disabled initialization, validation and both mock plans. Running `scripts/compare-provider-versions.py --root data/stream-analytics --candidate hashicorp/azurerm=4.58.0` also passed validation and both plans. Changing the metric category in a disposable copy failed the default assertion on 5.16.0, and the opt-out case still passed.

Bicep CLI 0.49.2 compiled `data/stream-analytics/bicep/main.bicep` without warnings. The compiled template contained one streaming job with three streaming units. These checks ran locally and ship with the change. A plan against an existing Azure deployment remains open.

## 2026-12-09 | Hub-spoke Terraform AVM pilot

Added a separate Terraform root for the Hub-spoke pilot. It uses Azure's Virtual Network module 0.23.0 for the hub, spokes and subnets and accepts the original starter's example inputs. The root README lists the three runnable variants and explains state separation, telemetry, monitoring and cost. The catalog and site export carry an independent verification status for each variant. [Hub-spoke starter](networking/hub-spoke-topology/README.md) · [Site export](catalog/site-coverage.md)

Locally ran `terraform init -backend=false`, `terraform validate` and `python tests/check_plans.py` on the AVM root with Terraform 1.12.0 and 1.13.5, AzureRM 4.58.0, AzAPI 2.14.0 and Random 3.9.1. Four plans covered subnet attachments, both peering directions, default routes and diagnostics, independent opt-outs, and a custom spoke. The checker caught a missing hub telemetry deployment in a disposable copy. The original Terraform starter passed all three mock plans. Bicep CLI 0.49.2 passed the original template and parameter checks, and the compiled template contained no workload monitoring resources.

The Hub-spoke workflow runs each implementation separately. Local evidence ships in the same commit. Live routing, diagnostics delivery and Azure permissions still need a target environment. The Bicep AVM pilot and public site update remain open.

## 2026-12-09 | Hub-spoke Bicep AVM and first rollout batch

The Hub-spoke Bicep variant uses the published VNet module 0.10.2. Bicep 0.49.2 compiled the starter and compared snapshots of the original and AVM for defaults, the shipped sample, and a customized spoke with the firewall disabled. Tests covered peerings, route and NSG attachments, all six outputs and the absence of workload diagnostics. Three scratch mutations independently broke the route attachment, reverse forwarding and module telemetry checks. [Hub-spoke local tests](networking/hub-spoke-topology/AVM_Bicep/tests/validate.py)

Private DNS Zones and ZRS managed disks each gained runnable Terraform and Bicep variants. With Terraform 1.13.5, two DNS mock plans verified zone links to both VNets and the monitoring switch, and three disk plans checked disk configuration and monitoring. Bicep 0.49.2 snapshots compared original and module-backed resources across three DNS configurations and two disk configurations. The DNS Terraform module emitted upstream warnings about the deprecated retry multiplier. The checks ran locally and ship with the code. Live DNS resolution and disk availability still require an Azure environment. [DNS variants](networking/private-dns-zones/README.md) · [Disk variants](storage/managed-disks-zrs/README.md)

## 2026-12-09 | AI services, recovery, integration and networking | AVM

Added 40 Terraform variants and 14 Bicep variants. The catalog lists 43 locally verified Terraform variants and 17 locally verified Bicep variants after this batch. Each starter README links its exact module release and local test commands. Terraform 1.13.5 initialized the pinned modules, validated the configurations and passed the checked-in mock plans. Bicep 0.49.2 compiled the originals and published modules, then compared the resource graphs and outputs under default and custom inputs. The code and tests ship in the same commit. Azure deployment and public site publication remain pending. [Per-starter assessment](catalog/avm-assessment.md)

## 2026-12-09 | Databases, AI, compute and integration | AVM

Added 48 Terraform and 48 Bicep implementations. Terraform 1.13.5 validated each configuration and passed its mock plans, including the relevant monitoring opt-outs. Bicep 0.49.2 compiled and compared the deployed resource graphs under default and custom inputs. The starter READMEs record pinned releases, reproduction commands and module settings that differ from the originals. These checks ran locally. The catalog and tests ship with this commit. The Azure environment and public site were untouched. [Per-language verification](catalog/avm-assessment.md)

## 2026-12-09 | Virtual WAN, workload networks, compute and governance | AVM

This batch adds 91 Terraform and 54 Bicep variants. The catalog now lists 182 Terraform and 119 Bicep local passes. Local validation used Terraform 1.13.5 or 1.17.3 as recorded per starter. The CI matrix selects a compatible version for each configuration. Inner-plan tests exercise settings that the module outputs do not expose, including WAF mode, Event Hubs capacity and Virtual WAN hub SKU. Bicep 0.49.2 compiled the original and variant, then compared their default and custom resource snapshots. The checked-in tests and catalog ship in the same commit. No Azure deployment or public site publication took place. [Per-starter evidence](catalog/avm-assessment.md)

## 2026-12-09 | Catalog-wide Azure Verified Modules rollout

Reviewed 279 distinct starters independently in Terraform and Bicep. The catalog records 218 locally verified Terraform variants and 223 locally verified Bicep variants. The 237 covered starters include 204 with both languages. Each missing variant has a reason, including unsupported resource types, required properties and module defaults that would change the original workload. [Assessment and exact implementation pins](catalog/avm-assessment.md) · [Compatibility decisions](catalog/avm-compatibility.json)

Local verification used Terraform mock plans and Bicep CLI 0.49.2 builds and snapshot comparisons. The Terraform variants contain 523 plan cases. Their starter READMEs identify the tested CLI, inputs and module versions. Tests include Redis authentication and database ownership, SQL failover settings, virtual network gateway SKUs and IP configuration, WAF mode and rule sets, and storage data protection. An Azure deployment and publication of the companion site were outside this rollout.

The final local checks also passed all 65 tests and 35 subtests under `scripts/tests`, the CAF scan across all 497 original and AVM Terraform roots, catalog regeneration, the site export regression tests and workflow lint. The Bicep rerun checked every published variant. Negative controls included a mismatched Key Vault tenant, a changed Redis authentication setting and a swapped Bastion public IP.

All 218 Terraform variants passed the mock-only guard. Terraform reported 253 AVM calls across 74 distinct module releases. Every provider in the installed module graphs matched the reviewed provider list, and all 773 root provider pins matched their local lockfiles. The selected CI Terraform version satisfies each installed module’s version constraint. The 56 variants initially verified with Terraform 1.17.3 whose CI jobs select 1.13.5 also passed validation and mock plans with 1.13.5.

Additional offline application checks ran in 23 isolated examples. Of 164 test cases, 163 passed. One optional Fabric media case requires accepting the Kusto emulator license and was skipped. A separate Spark and Delta replay against local Cosmos preserved the Delta version and produced the expected three documents.

The gateway examples now use supported AZ SKUs, and the two Application Gateway WAF examples attach dedicated policies. Existing gateways have separate migration instructions. Data Lake Storage Gen2 uses soft delete with hierarchical namespaces. The classic CDN examples read the existing profile and retain its origin timeout. [VPN gateway migration](networking/vpn-gateway/README.md) · [Application Gateway WAF](web/app-gateway-waf-v2/README.md) · [Data Lake Storage](data/data-lake-with-azure-data-lake-storage/README.md) · [Classic CDN](web/cdn-blob-static-site/README.md)

## December 11, 2026 — native provider upgrades and enterprise file shares

At `e885d482`, 22 native Terraform roots passed formatting, backend-disabled initialization and validation with Terraform 1.13.5. Across the seven DNS, four Retail and Grafana, and thirteen AzAPI configurations, 88 distinct mock plans passed. This includes both subscription vending modes and the cross-region AKS registry fixtures. Four original Bicep templates in the Retail and Grafana group compiled and both subscription vending snapshots passed. The separate forced-provider sweep covered all 283 native roots. Existing-state upgrade plans and hosted Grafana dashboards still require target environments. [Provider review and results](catalog/terraform-provider-review.md)

At `b16061d5`, Azure File Sync added private endpoint preparation and public-client restrictions to both native templates. The four Terraform mock plans passed. Bicep 0.49.2 compiled the template and sample, checked the identity stages and evaluated three network snapshots. The repository now maps 79 of 206 scenarios. The connected Windows file server, SMB and replication acceptance checks remain open. These checks used local tools and no Azure deployments. [File Sync setup and acceptance](storage/azure-file-sync/README.md#private-access-for-an-enterprise-file-share)

## December 11, 2026 — Synapse Link, Event Grid and File Sync adoption

The Synapse Link migrations at `39df8828` passed four native Terraform mock plans. Tests in disposable copies detected a partition-key case change and a throughput override. The two Event Grid migrations at `d27d35a7` and `eff0c169` passed five plans, including the archive-disabled path. All four native roots passed formatting, backend-disabled initialization and validation. Their Bicep entry points compiled. [Provider results](catalog/terraform-provider-review.md#december-11-synapse-link-and-event-grid-migrations)

At `51bc5f23`, File Sync requires the current storage firewall and sync ingress policy when an operator adds private endpoints. Seven Terraform mock plans and five Bicep snapshots passed. The Bicep test also checked that supplying endpoint IDs alone is rejected. Existing-state upgrade plans, event delivery, and file replication and SMB access still need an authorized target environment. [File Sync adoption](storage/azure-file-sync/README.md#private-access-for-an-enterprise-file-share)

The local PR checks passed for all 24 affected AVM Terraform variants (74 mock plans) and all 21 affected AVM Bicep variants (43 configuration comparisons). The CAF scan passed all 497 applicable starters. The 26 native provider migration roots passed 97 distinct mock cases with their selected provider versions, including the separate subscription vending and cross-region AKS fixtures. GitHub Actions was disabled for this repository at merge preparation.

## December 11, 2026 — federated credential parent IDs

At `7ca2adce`, the Management Groups and Managed Identity Federation native Terraform roots passed formatting, backend-disabled initialization and validation on AzureRM 5.16.0. Five Management Groups and two AKS credential mock plans passed. Negative controls detected the wrong parent identity. The Management Groups reporting fixture passed, both native Bicep entry points compiled, and the two native governance snapshots covered reporting on and off. The two AVM Bicep variants passed four configurations and the managed identity AVM Terraform variant passed both mock plans on its selected 4.x provider.

A synthetic provider state check identified a potential credential replacement when planning a direct 3.x upgrade with refresh disabled. Existing deployments still need a refreshed plan and a token exchange on the target identity. All checks ran locally without Azure deployment. [State upgrade and comparison results](catalog/terraform-provider-review.md#december-11-federated-credential-migrations)

## December 11, 2026 — activity log alert locations

At `0985a16f`, the five native alerts in Monitor Alerts, Service Health and Azure Advisor kept their former global locations on AzureRM 5.16.0. All six native mock plans passed on Terraform 1.11.0 and 1.13.5. The three native Bicep templates compiled. Across the six affected AVM variants, six Terraform mock plans and six Bicep comparisons passed. Existing deployments still need a refreshed plan and a delivery check. [Alert rules, state check and provider comparison](catalog/terraform-provider-review.md#december-11-activity-log-alert-migrations)

## 2026-12-11 | Remaining Terraform provider migrations | Refreshed

Sixteen native configurations now validate with the four candidate providers. Five AKS starters also exercise their full registry role assignment in both mock plans. The provider review records the resource and state checks for Defender, Recovery Services, SAP, portal dashboards, Moodle, Redis/Cosmos, blob backup and networking. [Migration and adoption notes](catalog/terraform-provider-review.md#december-11-remaining-native-migrations)

At `712f6195`, all 283 roots passed formatting, initialization and validation on their selected providers. The 282 suites passed 697 cases, including two targeted suites. With the four candidate providers forced, 279 roots validated and 277 suites passed 685 cases. Four removed resource types and the Grafana Essential tier retain their tested pins. The reusable template has no suite. [Selected providers](catalog/terraform-audit.json) · [Candidate results](catalog/terraform-provider-compatibility.json)

All 19 affected AVM Terraform checks and 19 AVM Bicep checks passed locally after formatting the backup vault variant. The CAF source scan passed for 497 native and AVM entries. Azure deployments, refreshed plans against existing resources and live service checks remain environment-specific.

## 2026-12-11 | Site Recovery resource group ownership | Refreshed

The native and AVM Terraform entry points for [Site Recovery](devops/site-recovery/README.md) and [AVS Site Recovery](disaster-recovery/site-recovery-avs/README.md) now keep a single state binding for the shared Azure resource group. At `143d6a35` all four roots passed formatting, initialization, validation and 12 full mock plans in total. Eight simulated upgrades kept the existing ARM ID and group location while forgetting the duplicate binding. The starter guides cover partial or customized state and the refreshed plan to review before applying in Azure. The change affects Terraform ownership only.

## 2026-12-11 | Six Architecture Center scenario mappings | Refreshed

Six scenarios now have tested infrastructure in both Terraform and Bicep. Azure Data Explorer accepts IoT Hub telemetry into a typed table. Two Azure Files workflows cover AD DS and hybrid shares. Application Gateway sends backend traffic through Azure Firewall. An Azure NetApp Files companion covers cross-region enterprise shares. The Data Factory finance pipeline loads SQL data through Delta tables and publishes validated totals. The inventory now records 85 mapped scenarios and 121 open scenarios. [Article-level evidence](catalog/architecture-scenario-reviews.json)

Local checks covered both IoT configurations and their shared four-field mapping, Windows ACLs, gateway routing, NetApp cutover controls, and a five-row TDS/Spark replay that published two balances totaling 920 cents. The scenario records link to the Terraform suites, Bicep snapshots and implementation commits. Target Azure subscriptions, networks, service identities and regional capacity are needed for live ingestion, Kerberos and File Sync, end-to-end traffic, replication failover and hosted notebook execution.

The final integration at `3bcb49cb` reran the seven changed Terraform roots on their selected and candidate providers and checked all 284 input fingerprints. Selected providers passed 283 suites with 709 cases. The forced candidates passed 278 suites with 697 cases. All 498 applicable CAF entries passed, along with 8 affected AVM variants, 15 inventory tests and the site coverage export tests. The catalog URL check still returned 12 historical 404 records. [Source dispositions](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement)

## 2026-12-11 | Six architecture scenarios across hybrid networking, databases and ingestion | Refreshed

Private AKS egress now uses an inspected firewall route. ExpressRoute has a staged carrier circuit, two private BGP links and a gateway connection. Hybrid DNS includes a working conditional forwarding example that passed UDP and TCP queries in both directions. The hardened Data Factory profile copied three closed SQL rows into storage on an isolated Docker network. The Oracle and SQL Server profiles include dedicated Azure NetApp volumes, host placement checks and recovery exercises. [Article-level evidence](catalog/architecture-scenario-reviews.json)

Each mapping identifies the tested Terraform and Bicep entry points. Live coverage needs a configured carrier and hybrid network, licensed database hosts and a landing zone for AKS and the self-hosted integration runtime. The Oracle and SQL Server recovery procedures require operator execution on those hosts. The inventory now maps 91 of 206 architecture scenarios.

At `e15558d1`, six integrated native Terraform roots ran with both provider selections and the full set of 286 input fingerprints matched. With the selected providers, 285 suites passed 723 mock cases. With the candidate providers, 282 roots validated and 280 suites passed 711 cases. The additional Data Explorer replay covers different line endings in the integrated checkout. All 10 affected AVM checks, 500 CAF entries, 15 inventory fixtures and the site coverage export passed locally.

## 2026-12-11 | Fabric lakehouse and reporting, regional Data Factory replay and AKS GPUs | Refreshed

Four scenarios now have reviewed implementations in both infrastructure languages. The Fabric notebook retained raw rows and batch lineage and handled a correction across regions. Its paginated Power BI report reconciled all three Delta tiers. Microsoft ReportViewer rendered the actual query result, and tampering with a local test balance or source reference produced the expected differences. The regional Data Factory recovery drill resumed from offset 2 and finished at offset 6 with six distinct rows totaling 148 cents. A private AKS GPU profile passed positive and negative scheduler tests. The pinned inference image on a physical NVIDIA RTX 4060 Laptop GPU produced four expected predictions and rejected three malformed requests. [Scenario evidence and live checks](catalog/architecture-scenario-reviews.json)

The three integrated Terraform roots ran with their selected and candidate providers and the inputs across all 286 roots matched the recorded results. With selected providers, 285 suites passed 725 mock cases. With the four candidate providers, 282 roots validated and 280 suites passed 713 cases. Eight affected AVM variants and 500 CAF entries passed locally. The inventory now maps 95 of 206 scenarios. Hosted Fabric access, regional failover timing and GPU node provisioning need Azure tenant verification.

## 2026-12-11 | Synapse change capture, enterprise orders, spoke connectivity, Teamcenter and video scoring | Refreshed

Five scenarios have new native Terraform and Bicep evidence. A Synapse Spark/Delta job replayed real Avro change events. An AMQP order workflow handled duplicate delivery and downstream failure. Spoke traffic can use a direct peering pair or inspected forward and return routes. A Teamcenter file service companion verifies encrypted SMB storage and a cross-zone replica. A timestamped Azure ML scoring job classified four decoded video frames and marked an interval with missing frames. The Azure ML SDK loaded the pinned model, compute identity and datastore paths. [Scenario evidence](catalog/architecture-scenario-reviews.json)

The five affected native roots ran with their selected and candidate providers. Inputs matched for all 286 roots. The 285 selected-provider suites passed 733 cases. With the four candidate providers, 282 validated and 280 suites passed 721 cases. All 500 applicable CAF entries passed. The dashboard ARM resource type was regenerated from the provider revision already frozen in the AVM source snapshot, restoring its assessment. The inventory maps 100 of 206 scenarios. Live carrier routes, licensed Teamcenter clients, Synapse and Azure ML execution and the hosted order workflow require their respective environments.

All 443 AVM matrix jobs passed locally, covering 219 Terraform and 224 Bicep entries. The full run exposed a hub-spoke inspector that expected a plan for an intentionally rejected configuration and two misaligned fields in the Blob Backup AVM input. Both workflows passed again after those fixes.

## 2026-12-11 | Private ingress, travel booking, ML releases, mainframe processing and image classification | Refreshed

Six more mappings bring reviewed coverage to 106 of 206 scenarios. Independent regional Front Door origins and mission-critical WAF gateways passed application failure and restoration tests. The travel API translated JSON bookings to SOAP and rejected invalid inputs. A local MLflow registry retained the better of three trained versions. GnuCOBOL and the restartable Azure Batch worker agreed on all six ledger records and their cash total. The image-processing worker recovered from a transient inference error and preserved one result per blob revision. [Scenario evidence and cloud prerequisites](catalog/architecture-scenario-reviews.json)

The integrated native Terraform runs covered eight changed roots. The input fingerprints matched all 289 roots. With selected providers, all 289 validated and 288 suites passed 744 cases. With candidate providers, 285 validated and 283 suites passed 732 cases. All 12 affected Azure Verified Module checks, 503 CAF entries and 15 inventory fixtures passed, along with the public coverage export. Local emulator and fixture results are recorded per scenario. Hosted private connectivity, real inference and supported production source systems need their owners.

## 2026-12-11 | Research release, evidence custody, multimodal content, polyglot data, private devices and independent CDNs | Refreshed

Six more verified mappings bring coverage to 112 of 206 scenarios. Independent verification checked an image digest and three signed handoff receipts. A separate research workflow approved an aggregate and rejected source-file export. Content processing recovered a PDF and audio intake without a second extraction. SQL orders retained their original prices when the Cosmos catalog changed. A private IoT upload retained its device correlation ID, and a two-CDN cache drill served two versioned assets through an origin outage. [Implementation evidence and remaining live checks](catalog/architecture-scenario-reviews.json)

The native Terraform audit matched 290 input fingerprints. Six roots ran again with both provider selections. All 290 selected-provider configurations validated, and 289 suites passed 757 cases. With candidate providers, 286 validated and 284 suites passed 745 cases. All 11 affected AVM jobs, 504 applicable CAF checks, 15 inventory fixtures and the site coverage export passed locally. Tenant identity, policy locking, real inference, global edge behavior and actual device delivery remain environment-specific.

## 2026-12-11 | Oracle VM migration, Fabric BI and warehouse, private APIs, Virtual WAN and certificate renewal | Refreshed

Six reviewed implementations bring coverage to 118 of 206 scenarios. Oracle Database Free preserved a 350-cent receipt across competing requests and client reconnects. Fabric warehouse loads reconciled five fact rows and 5,850 cents, while role-scoped Power BI measures returned 5,400 and 350 cents from a separate source fixture. The API and Virtual WAN tests used isolated networks to check allowed and denied routes. Two genuine TLS handshakes verified the certificate before and after external-CA renewal. [Per-scenario verification](catalog/architecture-scenario-reviews.json)

The native Terraform audit matched 292 input fingerprints and reran five changed roots. All 292 selected-provider configurations validated, and 291 suites passed 767 cases. With candidate providers, 288 validated and 286 suites passed 755 cases. Eight affected AVM jobs, 506 CAF entries, 15 inventory fixtures and the coverage export passed locally. Production Data Guard, tenant BI roles, hosted controls and physical network behavior require their respective environments.

## 2026-12-11 | Exadata migration, industrial telemetry, retail analytics, DataOps, recovery and private app access | Refreshed

Six reviewed implementations bring coverage to 124 of 206 scenarios. An Oracle Data Pump export and import preserved two tables and 13,005 cents. An OPC UA worker survived an offline restart, and the retail AMQP/Kusto pipeline applied two distinct inventory movements from six deliveries. The Fabric release test promoted and rolled back the same SQL digest across independent environments. A recovery drill restored an approved point containing four facts, 5,750 cents and the customized production view. An authenticated cross-tenant app test exercised private requests before and after approval and revocation. [Scenario verification](catalog/architecture-scenario-reviews.json)

All 293 native Terraform roots validated. The 292 mock suites passed 781 cases on selected providers. Candidate providers validated 289 roots and passed 287 suites with 769 cases. Thirteen affected AVM jobs, 507 CAF entries, 15 inventory fixtures and the site coverage export passed. Live checks include licensed Exadata and ZDM, cross-tenant approval propagation, Fabric connector registration and regional capacity, and industrial device trust.

## 2026-12-11 | Regional and single-hub DNS, multitenant AKS, edge inference and SMB sales analytics | Refreshed

Six reviewed implementations bring coverage to 130 of 206 scenarios. Real DNS queries from a branch and two spoke clients checked private Blob answers, corporate forwarding and selection of an alternate resolver after the preferred endpoint stopped. Kubernetes routed two TLS tenants and rejected ungranted routes. Two ONNX models ran through an offline restart and forwarded three queued camera results. Spark and independent Delta and SQL readers reconciled five paid orders and 5,450 cents. [Scenario verification](catalog/architecture-scenario-reviews.json)

All 295 native Terraform configurations validated. The 294 suites passed 790 selected-provider cases. With candidate providers, 291 configurations validated and 289 suites passed 778 cases. Seven affected AVM jobs, 509 CAF entries, 15 inventory fixtures and the site coverage export passed locally. Azure DNS and Private Link propagation, live ALB reconciliation, device hardware and the hosted Unity Catalog mirror remain target-environment checks.

## 2026-12-11 | Baseline VM tiers, shared landing zone, isolated App Service, Atlas, streaming and online scoring | Refreshed

Six implementations bring coverage to 136 of 206 scenarios. TLS reached the front and API VM tiers through isolated networks and the API journal survived restart. The landing-zone check evaluated reciprocal peering, shared monitoring and effective region-policy state. A MongoDB client used SRV and TLS for an authenticated majority write, and isolated App Service web/API components read persisted catalog data after Cosmos recovery. Kubernetes stream processing resumed after pod deletion and a blocked write. Separate model deployments returned 110 kW, 112 kW and 110 kW across promotion and rollback. [Scenario verification](catalog/architecture-scenario-reviews.json)

All 298 native Terraform configurations validated, and 297 suites passed 802 cases with selected providers. Candidate providers validated 294 and passed 292 suites with 790 cases. Twelve affected AVM workflow jobs, 512 CAF entries, 18 CAF regressions, 15 inventory fixtures and the site export passed. Azure routing and policy evaluation, Atlas service acceptance and backup restoration, and managed application and ML reconciliation need their target environments.

## 2026-12-11 — Regional routing, durable batches and document indexing

The isolated App Service catalog survived a cache node failure. A JMS batch redelivered an interrupted payment without duplicating its database receipt. FRRouting and WireGuard exercised two distinct routing failures across the NVA and SD-WAN scenarios. COBOL and Java pricing results reconciled through TDS, and an object-detection and OCR workflow indexed the matching text. The SharePoint connector, hosted models and the Azure routing and service deployments require their target environments. [Scenario verification](catalog/architecture-scenario-reviews.json)

Coverage reached 142 of 206 scenarios. All 299 native roots validated and 298 suites passed 809 cases. The candidate providers validated 295 roots and passed 293 suites with 797 cases. The complete AVM matrix passed 219 Terraform and 224 Bicep jobs. The CAF scan passed 513 entries, and the inventory, AVM parser and site export checks passed.

## 2026-12-11 — Private ingress, immutable recovery and policy promotion

Db2 changes reached a SQL target in bounded windows. An Envoy gateway reached a private cluster, and the Helm release pipeline rolled back unhealthy releases. Independent object-locked stores recovered four PostgreSQL records while the source and primary backup were offline. Microsoft365DSC compiled staged Teams policies, and a Chromium client completed the API Management authorization flow. Tenant deployment, hosted reconciliation and licensed service checks remain with the matching implementation records. [Scenario verification](catalog/architecture-scenario-reviews.json)

Coverage reached 148 of 206 scenarios. All 301 native roots validated and 300 suites passed 821 cases. The candidate providers validated 297 roots and passed 295 suites with 809 cases. All ten affected AVM jobs, 515 CAF entries, the inventory fixtures and site export passed.

## 2026-12-11 — Container admission, regional recovery and disconnected applications

The AKS release profile checked signed-off image digests and a Windows 365 pilot checked its network and Graph configuration. Staging and production consumed separate signed infrastructure plans. A three-tier regional cutover and failback preserved all three order receipts. Two Slurm workers matched 396 reference temperatures. A desktop profile recovered across two Samba shares and disconnected dispatch preserved its conflicting record for review. Managed service, tenant and cluster checks are recorded per scenario. [Scenario verification](catalog/architecture-scenario-reviews.json)

Coverage reached 155 of 206 scenarios. All 307 native Terraform roots validated and 306 suites passed 833 cases. The complete candidate-provider comparison validated 303 roots and passed 301 suites with 821 cases. All eleven affected AVM jobs, 517 CAF entries, 19 CAF regressions, 15 inventory fixtures and the site export passed.

## 2026-12-11 — Directory and desktop recovery, private applications and SQL inventory

Six scenarios bring coverage to 161 of 206. A client obtained a fresh Kerberos service ticket after two controllers stopped, and a new group replicated back when the source returned. The Azure Local RemoteApp persisted a pilot note, AIX case records reconciled on a private RHEL target, and a SQL Server inventory witness matched Arc and policy fixtures. An isolated expense application survived a database outage, and branch access to multitenant App Service recovered after routing and DNS faults. Three Outlook scenarios retain their live-client acceptance items. [Scenario evidence](catalog/architecture-scenario-reviews.json)

All 311 native roots validated and 310 suites passed 853 cases. Candidate providers validated 307 roots and passed 305 suites with 841 cases. Ten affected AVM jobs, 520 CAF entries, 20 CAF regression tests, 15 inventory fixtures and the site export passed.

## 2026-12-11 — Hybrid recovery, tenant migration, Foundry workflows and regional routing

Six scenarios bring coverage to 167 of 206. The Azure Local AKS drill reconciled a stateful release through Flux, and the Arc SQL recovery drill recovered committed writes on a separate SQL engine. A cross-tenant migration used two HTTP applications and three authenticated storage emulators to exercise cutover and rollback. The two-agent stockroom workflow resumed after a model outage and recorded one order after a lost acknowledgement. A private Foundry chat client exercised identity and application scope. Eight Linux guests verified regional inspection and real BGP failover in the Virtual WAN profile. Each scenario records its remaining physical, cloud or tenant acceptance checks. [Scenario evidence](catalog/architecture-scenario-reviews.json)

All 316 native roots validated and 315 suites passed 878 cases. Candidate providers validated 312 roots and passed 310 suites with 866 cases. Eight affected AVM jobs, 524 CAF entries, 20 CAF regression tests, 15 architecture inventory tests and the site coverage export passed.

## 2026-12-11 — Azure Local, security operations and encrypted database recovery

Seven scenarios bring coverage to 174 of 206. Two Azure Local profiles exercised an AKS application and the logical networks for switchless clusters. The database drills restored encrypted backups across two SQL engines and served a tagged inference workload from a storage clone. Security drills checked benchmark policies, the effect and release of an incident-driven access block, and correlation of Defender signals across three products. The scenario reviews identify which results require physical switches and hosts, licensed services, or a live Azure tenant. [Scenario evidence](catalog/architecture-scenario-reviews.json)

All 321 native Terraform roots validated. The 320 available suites passed 903 cases. Candidate providers validated 317 roots and passed 891 cases across 315 suites. Five affected AVM jobs passed, along with 527 applicable CAF entries, 21 CAF regression tests, 15 architecture inventory tests and the site coverage export.

## 2026-12-11 — Private OpenShift, agent routing and IBM MQ recovery

Three verified scenarios bring coverage to 177 of 206. The OpenShift pilot enforced private payment-service access and reconciled a balanced batch. The AKS agent factory routed requests across 244 registrations and bounded inference retries. A real IBM MQ restart delivered separate immutable receipts and a repeat notification to Azure Storage emulators. AIX and IBM i staging, z/OS transaction replay and a TIC 3.0 firewall export now include executable evidence and specific licensed or agency acceptance steps. [Scenario evidence](catalog/architecture-scenario-reviews.json)

All 326 native Terraform roots validated, and 325 suites passed 916 cases. Candidate providers validated 322 roots and passed 904 cases across 320 suites. Nine affected AVM checks, 529 applicable CAF entries, the CAF and architecture inventory regressions, and the site coverage export passed.

## 2026-12-11 — Private VM access, SAP recovery and licensed product pilots

Two more scenarios have verified Terraform and Bicep implementations, bringing coverage to 179 of 206. The private VM operator drill recorded the assigned guest login, the denied login and the blocked direct route. The three-subscription SAP landscape recovered the original bytes after the source stopped. The licensed product pilots now include executable acceptance checks for Maximo, ArcGIS, Teamcenter, SharePoint, SAS, Raincode and four mainframe data products. A separate Entra-to-AWS pilot verifies the SAML assignment and session evidence. Each of the 27 open scenarios has related code and a recorded gap. [Scenario evidence](catalog/architecture-scenario-reviews.json)

All 332 native Terraform roots validated, and 331 suites passed 943 cases. Candidate providers validated 328 roots and passed 931 cases across 326 suites. All 21 affected AVM checks, 532 applicable CAF entries, the CAF and architecture fixtures, and the site coverage export passed. Cloud deployments and licensed product acceptance remain open.

## 2026-12-11 — SAP recovery and final architecture acceptance worklist

Protected SAP internet connectivity brings verified infrastructure coverage to 180 of 206 scenarios. All 26 open scenarios have implementation code, local evidence and a specific live acceptance step. The backlog groups them by the SAP, mainframe, enterprise application or security team that can supply the required environment. [Acceptance worklist](BACKLOG.md#architecture-implementation-worklist)

The SAP drills exercised routed TLS and dispatcher loss, Oracle export and restore, Windows SMB recovery, SUSE Salt convergence and drift repair, HANA fencing order, S/4HANA application routing and BW fiscal-year reporting. The reporting drill kept its database read-only and detected both a wrong total and database loss. The source reviews distinguish real local services from licensed product and tenant operations. Exchange, Grafana, SharePoint and the packaged Raincode compiler job also have corrected validation or runtime behavior. [Article evidence](catalog/architecture-scenario-reviews.json)

All 337 native Terraform roots validated and 336 suites passed 965 cases. Candidate providers validated 333 roots and passed 953 cases across 331 suites. All 750 active Bicep files and 293 Bicep suites passed, as did 23 affected AVM checks and all 121 Terraform examples. The file audit found zero parse errors and zero unresolved local-file links across 9,447 tracked files. Five historical provider exceptions and seven archived Bicep fragments remain documented. [Repository audit](catalog/repository-audit.md)
