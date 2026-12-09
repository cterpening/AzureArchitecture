# Repository audit

Repository coverage and changed starters were checked December 9, 2026. The .NET 11 Serverless API and carbon-scoring unit tests and the .NET 10 web build ran again on December 9. Functions host and browser checks below also include the December 8 audit. Terraform used backend-disabled initialization and credential-free mock providers. Bicep compiled to ARM templates. Application tests used local processes, emulators and SDK test servers. Azure permissions, live service availability, regional quota, migrations and traffic cutovers require environment-specific verification.

## Architecture Center coverage

Microsoft Learn Browse and the English table of contents indexed **505 distinct pages**. The inventory records all 207 architecture scenarios, 296 guidance pages and two navigation pages. **45 scenarios** have a confirmed starter relationship. All 45 have workload entries in Terraform and Bicep. For the chat baseline, use the opt-in Bicep workload parameter file. The original JSON example creates a resource group. Of the **162 remaining scenario gaps**, 117 have related code and 45 have no matching starter. Each unmatched article now has a proposed next implementation or acceptance check. Microsoft’s threat-mapping exercise is tracked as guidance. Seven guidance pages also link to starters. [Article-by-article coverage](architecture-center-coverage.md) · [Scenario reviews](architecture-scenario-reviews.json)

The private catalog registers **all 276 starter folders under 284 IDs**. Every folder has both a Terraform and a Bicep entry. The URL checker verified **270 of 282** source links. Twelve records refer to eleven distinct historical URLs that return HTTP 404. Both IDs without a URL have a documented custom origin. Review of the 60 previously unresolved origins established 59 source citations and one custom starter. For two unavailable original citations, the evidence names separate live product references. A citation can establish provenance without establishing architecture coverage. [Source records](starter-provenance-review.json) · [Quarterly changelog review](quarterly-architecture-center-review.md)

## Local checks

| Check | Result |
| --- | --- |
| Terraform | **277 roots** passed formatting, initialization and provider schema validation. Across 276 starters, **621 mock-plan cases passed**. Of those starters, 269 passed full-graph plans, six AKS starters passed targeted replays, and one mission-critical starter uses explicitly targeted plans. The reusable template received static checks. The audit records each tested input hash, provider version, warning and excluded address. [Per-root results](terraform-audit.json) |
| Terraform example inputs | **103/103** passed input-only plans against the actual variable declarations. The credential-pattern scan covered 1,778 tracked Terraform files and found zero matching literals. [Example results](terraform-examples-audit.json) |
| CAF and diagnostics | **276/276** starters passed the applicable checks. All 276 declare the required tags. Managed identity applies to 275, and the network security module has one resource-type-limited exception. For diagnostics, 243 declare settings and 33 have reviewed exceptions. Of 36 service-specific settings, 20 have documented outcomes, 13 discover supported categories, and three require an operator selection verified against the actual resource. Twelve local discovery cases and five compiled ARM regressions passed. [CAF report](../scripts/caf-scan-report.md) · [Category evidence](diagnostic-category-review.md) |
| Bicep | **338 active files** compiled, including 275 starter entry points and the guidance-only Azure Blueprints entry. All 37 current JSON parameter samples and 15 Bicep parameter files passed structural checks. All **39 starter suites** passed. The compiler issued 87 warnings across active file invocations. Seven historical split fragments still fail standalone compilation and account for 18 more warnings. [Per-file results](bicep-audit.json) |
| .NET and local Functions | The Serverless API passed **five xUnit tests** on .NET 11, published for Linux x64 and served all six routes under Core Tools and Azurite. Eight HTTP checks covered success and invalid input. The .NET 11 carbon scoring Function also passed three xUnit tests and six local scenarios with Azurite, including a retry after an interrupted write. The Event Grid and Service Bus .NET 11 workers and the Event Hubs .NET 10 Premium worker published independently. The documented local OrderCreated request returned HTTP 202 and the Event Grid worker logged the expected order ID, customer and amount. The .NET 10 basic web application built and its home and health endpoints returned 200. Its SQL-backed endpoint returned 503 when started without a database. [Serverless API](../integration/serverless-api/README.md) · [Event workers](../integration/event-driven-architecture/examples/README.md) · [Refresh receipts](../STARTER_REFRESH_LOG.md) |
| Python and catalog tooling | **45 Python tests and 33 subtests** passed with the Bicep CLI enabled. Batch and chat tests exercised actual SDK calls against local HTTP servers. Azure Batch SDK authentication emitted 16 datetime deprecation warnings. The dependency checker passed. The Redis change-feed and IPv6 probe suites passed 12 and two separate tests respectively. All twelve architecture-inventory fixtures and the PowerShell site-coverage export tests passed. [Application and tooling results](../STARTER_REFRESH_LOG.md) |
| PowerShell, Bash, SQL and browser | PowerShell parsed 12 current and four historical scripts. Bash syntax-checked eight scripts, Node checked standalone JavaScript, and Microsoft ScriptDom parsed the Stream Analytics SQL into three batches. Local browser checks exercised the static site and chat rendering. Four older bulk monitoring scripts are archived as source text. [Monitoring migration archive](../scripts/archive/monitoring-migrations/) |
| WordPress runtime | Both pinned WordPress images completed first boot against MySQL 8.4 over TLS in Docker, verified the initial owner’s password and retained a post after restart. The AKS installer also passed a repeat invocation. Azure networking, Key Vault resolution and platform storage integration require a target environment. [App Service](../web/wordpress-app-service/README.md) · [AKS](../web/wordpress-aks/README.md) |
| New application and integration checks | Nine MongoDB mirror cases ran with a real replica set and Azurite. Nine Fabric REST tests exercised ADLS and S3 shortcuts. The cache-aside API passed 13 cases using PostgreSQL and Redis. Seven QDK/SDK tests simulated circuits and checked the uploaded QIR profile. Seven hosted chat tests, gateway caller and policy tests, two local Kubernetes clusters exercising promotion and rollback, a Terraform watcher state migration, and four Maximo preflight tests cover additional behaviors. [Dated results and remaining live checks](../STARTER_REFRESH_LOG.md) |
| Repository files | Checked **5,708 tracked files** and parsed 3,314 in the supported formats. There were **zero parse errors and zero unresolved local-file links**. 387 archived preview files contain 13,904 links that resolve from their byte-identical published copies. The local-file checker excludes external URLs and fragment identifiers. [File checker](../scripts/audit_repository_files.py) |

The Terraform report retains results for unchanged input hashes and reruns the affected roots. It covers all current roots. The network module compared 22 security rules in both the public and restricted configurations against its compiled Bicep equivalent. [Rule comparison](../networking/network-security-module/tests/check_rule_parity.py)

The six partial AKS plans depend on Azure-generated kubelet identity collections. Eighteen additional fixture trials on Terraform 1.13.5 and AzureRM 3.117.1 verified that overriding the cluster ID still leaves that nested collection empty. All 12 default and monitoring-off targeted replays passed. The per-root results list excluded role assignments and outputs. [Terraform mock behavior](https://developer.hashicorp.com/terraform/language/tests/mocking#repeated-blocks-and-nested-attributes)

Three historical diagram replay checks differ from their frozen outputs. Team-review and team-next-ten detected changed sources. Container-apps-icon produced different bytes and passed its 485 package link checks. Review current source and labels before publishing a replacement package.

## Repeat the checks

Use Python 3.10 or later, PowerShell 7, Terraform 1.13.5, Bicep CLI 0.49.2 and .NET SDKs 10.0.405 and 11.0.101. Run from the repository root. Write fresh reports to a working directory before replacing reviewed evidence.

```powershell
python -m pip install PyYAML requests markdown-it-py Pillow pytest python-hcl2==7.3.1
python scripts/audit_repository_files.py --output files-local.json
python scripts/audit-terraform.py --terraform terraform --jobs 4 --output terraform-local.json
python scripts/audit-terraform-examples.py --terraform terraform --output examples-local.json
bicep restore governance/sovereign-landing-zone/bicep/main.bicep
bicep restore governance/enterprise-scale-landing-zone/examples/subscription-vending/bicep/main.bicep
python scripts/audit-bicep.py --bicep bicep --jobs 4 --report bicep-local.json
python scripts/test-architecture-inventory.py
python scripts/reconcile-architecture-inventory.py --report inventory-drift.json
./scripts/caf-scan.ps1 -FailOnGap -OutputPath caf-local.md
./scripts/test-site-coverage-export.ps1
./scripts/check-catalog-coverage.ps1 -OutputPath catalog-links-local.md
dotnet build web/basic-web-application/examples/BasicWebApp.csproj
dotnet test integration/serverless-api/tests/dotnet/ServerlessApi.Tests.csproj
dotnet test compute/functions-flex-consumption/examples/carbon-intensity/tests/CarbonIntensity.Tests.csproj
```

Install the example dependencies in a Python virtual environment before running the application and tooling suites.

```powershell
python -m pip install python-hcl2==7.3.1 -r ai-ml/azure-openai-chat-baseline/examples/requirements.txt -r compute/batch-processing-azure-batch/examples/requirements.txt -r data/real-time-analytics-stream-analytics/examples/requirements.txt
$env:BICEP_CLI = (Get-Command bicep).Source
$env:TERRAFORM_CLI = (Get-Command terraform).Source
python -m pytest -q scripts/tests ai-ml/azure-openai-chat-baseline/examples/tests compute/batch-processing-azure-batch/examples/tests data/real-time-analytics-stream-analytics/examples/tests
```

The new starters document their workload-specific commands and dependencies. [WordPress on AKS](../web/wordpress-aks/README.md) · [WordPress on App Service](../web/wordpress-app-service/README.md) · [Redis change-feed consumer](../database/event-driven-redis-cosmos/README.md) · [Gateway monitoring](../ai-ml/openai-apim-gateway/README.md) · [Grounded Word export](../ai-ml/azure-openai-chat-baseline/DOCUMENT_GENERATION.md)

The Terraform checker accepts a read-only provider mirror via `--plugin-dir` and repeatable `--root` arguments. Its exit status calls out partial mock coverage. The Bicep report preserves standalone fragment failures, and the catalog link checker returns a failure while unresolved links remain. [Starter validation checklist](../STARTER_VALIDATION.md) · [Work log](../STARTER_REFRESH_LOG.md)

## Service lifecycle and decisions

[Component lifecycle review](component-lifecycle-review.md) records the .NET, Node.js, Spark, OS image and SDK upgrades, plus service retirement and tenant restrictions. [Active backlog](../BACKLOG.md) records the remaining article gaps, the production model decision, resource-specific diagnostic evidence, historical URLs and the next dated rechecks.
