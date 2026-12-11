# Repository audit

Repository coverage and changed starters were checked December 9, 2026. The .NET 11 Serverless API and carbon-scoring unit tests and the .NET 10 web build ran again on December 9. Functions host and browser checks below also include the December 8 audit. Terraform used backend-disabled initialization and credential-free mock providers. Bicep compiled to ARM templates. Application tests used local processes, emulators and SDK test servers. Azure permissions, live service availability, regional quota, migrations and traffic cutovers require environment-specific verification.

These checks ran locally. GitHub Actions was disabled at the time of the audit.

## Architecture Center coverage

Microsoft Learn Browse and the English table of contents indexed **505 distinct pages**. The inventory records 206 architecture scenarios, 297 guidance pages and two navigation pages. Following the December 11 implementation review, **85 scenarios** have a confirmed starter relationship in Terraform and Bicep. Of the **121 open scenarios**, 87 have related code and 34 have no matching starter. Each open article has a proposed implementation or acceptance check. Seven guidance pages also link to starters. [Article-by-article coverage](architecture-center-coverage.md) · [Scenario reviews](architecture-scenario-reviews.json)

The catalog registers **279 starter folders under 287 IDs**. Every folder has both infrastructure entry points. The URL checker received HTTP 200 for **273 of 285** source records. Twelve records point to eleven historical URLs that returned HTTP 404. The two IDs without a URL have a documented custom origin. Of 60 formerly unresolved origins, the review established 59 source citations and one custom starter. [Source records](starter-provenance-review.json) · [Quarterly review](quarterly-architecture-center-review.md)

## Local checks

| Check | Result |
| --- | --- |
| Native Terraform | **283 roots** passed formatting, backend-disabled initialization and provider schema validation. **678 mock-plan cases passed.** 275 roots passed full-graph suites. Five AKS roots passed targeted replays after the mock omitted their Azure-generated kubelet identity. The Istio and Mission Critical Baseline starters use targeted suites. The reusable template received static checks. Counts include standalone example roots. [Per-root results](terraform-audit.json) |
| Candidate Terraform providers | All four candidate releases were tested together across 283 original roots. 236 passed schema validation, 228 passed their mock suites (518 cases), seven encountered mock-plan errors, and the template has no suite. The 47 remaining roots have native validation diagnostics. [Compatibility review](terraform-provider-review.md) · [Diagnostics by root](terraform-provider-compatibility.json) |
| Terraform example inputs | **119/119** standard `terraform.tfvars.example` files passed input-only plans against the actual variable declarations. The credential-pattern scan covered 3,231 tracked Terraform files and found zero matching literals. [Example results](terraform-examples-audit.json) |
| CAF and diagnostics | **279/279** starters passed the applicable source checks and declare all six required tag keys. Managed identity applies to 278. The network security module has a resource-type-limited exception. 247 declare diagnostic settings and 32 have reviewed exceptions. The earlier service-specific review records the disposition of its original 36 settings. [CAF report](../scripts/caf-scan-report.md) · [Category evidence](diagnostic-category-review.md) |
| Bicep | **377 active files** compiled with zero structural failures, including 278 starter entry points, 3 companion entry points and the guidance-only Azure Blueprints entry. 37 JSON parameter samples and 26 Bicep parameter files passed their checks. **59/59 suites passed**. The compiler recorded 77 warnings across active compilations. Seven historical split fragments still fail standalone compilation and account for 18 warnings. [Per-file results](bicep-audit.json) |
| .NET and local Functions | The Serverless API passed **five xUnit tests** on .NET 11, published for Linux x64 and served all six routes under Core Tools and Azurite. Eight HTTP checks covered success and invalid input. The .NET 11 carbon scoring Function also passed three xUnit tests and six local scenarios with Azurite, including a retry after an interrupted write. The Event Grid and Service Bus .NET 11 workers and the Event Hubs .NET 10 Premium worker published independently. The documented local OrderCreated request returned HTTP 202 and the Event Grid worker logged the expected order ID, customer and amount. The .NET 10 basic web application built and its home and health endpoints returned 200. Its SQL-backed endpoint returned 503 when started without a database. [Serverless API](../integration/serverless-api/README.md) · [Event workers](../integration/event-driven-architecture/examples/README.md) · [Refresh receipts](../STARTER_REFRESH_LOG.md) |
| Python and catalog tooling | **59 tests and 45 subtests** passed in the combined application and tooling suite. Batch and chat tests used actual SDKs against local HTTP servers. The Azure Batch SDK emitted 16 datetime deprecation warnings. The dependency check, 15 architecture-inventory fixtures and PowerShell site-coverage export tests passed. [Application and tooling results](../STARTER_REFRESH_LOG.md) |
| PowerShell, Bash, SQL and browser | PowerShell parsed 15 current and four archived scripts. Bash checked 11 shell scripts and Node checked 4 standalone JavaScript files. Microsoft ScriptDom parsed three Stream Analytics SQL batches and twelve write-through SQL batches. Previous local browser checks covered the static site and chat rendering. [Monitoring migration archive](../scripts/archive/monitoring-migrations/) · [SQL write-through starter](../database/write-through-redis-sql/README.md) |
| WordPress runtime | Both pinned WordPress images completed first boot against MySQL 8.4 over TLS in Docker, verified the initial owner’s password and retained a post after restart. The AKS installer also passed a repeat invocation. Azure networking, Key Vault resolution and platform storage integration require a target environment. [App Service](../web/wordpress-app-service/README.md) · [AKS](../web/wordpress-aks/README.md) |
| New application and integration checks | Nine MongoDB mirror cases ran with a real replica set and Azurite. Nine Fabric REST tests exercised ADLS and S3 shortcuts. The cache-aside API passed 13 cases using PostgreSQL and Redis. Seven QDK/SDK tests simulated circuits and checked the uploaded QIR profile. Seven hosted chat tests, gateway caller and policy tests, two local Kubernetes clusters exercising promotion and rollback, a Terraform watcher state migration, and four Maximo preflight tests cover additional behaviors. [Dated results and remaining live checks](../STARTER_REFRESH_LOG.md) |
| Additional workload checks | Real Spark and Delta checkpoint recovery preserved three distinct trips. Two Moodle nodes served a shared course file after the original node stopped. The SQL write-through application passed ten tests, six using Babelfish over TDS and Redis. Other checks exercised a local Kusto emulator, SFTP archive retrieval, mainframe conversion, Flux reconciliation and a Kubernetes pipeline rollback. [Dated test receipts](../STARTER_REFRESH_LOG.md) |
| Repository files | Checked **8,044 tracked files** and parsed 3,559 in supported formats. There were **zero parse errors and zero unresolved local-file links**. 26 archived preview files contain 156 local links that resolve from their byte-identical published copies. The file checker excludes external URLs and fragment identifiers. [File checker](../scripts/audit_repository_files.py) |

At `985e0cafdc`, all 279 catalogued native Terraform configurations ran from their new `terraform/` directories, alongside the reusable template and three standalone companion roots. For every root, the native and candidate audits matched the pre-move validation outcomes and mock case counts. Each recorded Terraform input fingerprint matched the checkout. The network module compared 22 security rules in both the public and restricted configurations against its compiled Bicep equivalent. [Rule comparison](../networking/network-security-module/tests/check_rule_parity.py)

An earlier investigation covered six partial AKS plans that depended on Azure-generated kubelet identity collections. Eighteen additional fixture trials on Terraform 1.13.5 and AzureRM 3.117.1 verified that overriding the cluster ID still leaves that nested collection empty. Repeating all six full plans with Terraform 1.17.3 reproduced the limitation. All 12 default and monitoring-off targeted replays passed on both CLI versions. The per-root results list excluded role assignments and outputs. [Terraform mock behavior](https://developer.hashicorp.com/terraform/language/tests/mocking#repeated-blocks-and-nested-attributes)

The 52 historical diagram packages now link to their Terraform source lines at the revision recorded in each manifest. All 6,202 distinct file-and-line references resolved within the 195 verified source files. All 387 archived previews matched their published copies byte for byte.

Three historical diagram replay checks differ from their frozen outputs. Team-review and team-next-ten detected changed sources. Container-apps-icon produced different bytes and passed its 485 package link checks. Review current source and labels before publishing a replacement package.

## Repeat the checks

Use Python 3.10 or later, PowerShell 7, Terraform 1.13.5, Bicep CLI 0.49.2 and .NET SDKs 10.0.405 and 11.0.101. Run from the repository root. Write fresh reports to a working directory before replacing reviewed evidence.

```powershell
python -m pip install PyYAML requests markdown-it-py Pillow pytest python-hcl2==7.3.1
python scripts/audit_repository_files.py --output files-local.json
python scripts/audit-terraform.py --native-only --terraform terraform --jobs 4 --output terraform-local.json
python scripts/audit-terraform-examples.py --terraform terraform --output examples-local.json
bicep restore governance/sovereign-landing-zone/bicep/main.bicep
bicep restore governance/enterprise-scale-landing-zone/examples/subscription-vending/bicep/main.bicep
git ls-files '*/AVM_Bicep/main.bicep' | ForEach-Object { bicep restore $_; if ($LASTEXITCODE) { throw "Module restore failed for $_" } }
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

The Terraform checker accepts a read-only provider mirror via `--plugin-dir` and repeatable `--root` arguments. Its exit status calls out partial mock coverage. The Bicep restore commands populate the CLI cache from the pinned public registry releases. The audit then compiles tracked files with `--no-restore`, checks workload types inside compiled modules, and discovers both original and AVM starter suites. The Bicep report preserves standalone fragment failures, and the catalog link checker returns a failure while unresolved links remain. [Starter validation checklist](../STARTER_VALIDATION.md) · [Work log](../STARTER_REFRESH_LOG.md)

## Service lifecycle and decisions

[Component lifecycle review](component-lifecycle-review.md) records the .NET, Node.js, Spark, OS image and SDK upgrades, plus service retirement and tenant restrictions. [Active backlog](../BACKLOG.md) records the remaining article gaps, the production model decision, resource-specific diagnostic evidence, historical URLs and the next dated rechecks.
