# Repository audit

Local checks completed December 8, 2026. Terraform used backend-disabled initialization and credential-free mock providers. Bicep compiled to ARM templates. Application tests used local processes, emulators and SDK test servers. Azure permissions, live service availability, regional quota, migrations and traffic cutovers require environment-specific verification.

## Architecture Center coverage

Microsoft Learn Browse and the English table of contents indexed **505 distinct pages**. The inventory records all 208 architecture scenarios, 295 guidance pages and two navigation pages. **28 scenarios** have a confirmed starter relationship. All 28 have a Terraform entry and 27 have a Bicep entry that counts toward the workload. The chat baseline's Bicep entry only creates a resource group. Of the **180 remaining scenario gaps**, 123 have related code and 57 have no matching starter. Seven guidance pages also link to starters. [Article-by-article coverage](architecture-center-coverage.md) · [Scenario reviews](architecture-scenario-reviews.json)

The private catalog registers **all 269 starter folders under 277 IDs**. The URL checker verified **204 of 216** supplied links and found **12 HTTP 404s**. Sixty-one IDs have no URL, including one recorded custom origin. Historical URLs, possible replacement articles and the 60 unverified origins have individual review records. The README index includes all 269 folders. [Source records](starter-provenance-review.json) · [Quarterly changelog review](quarterly-architecture-center-review.md)

## Local checks

| Check | Result |
| --- | --- |
| Terraform | **268 roots** passed formatting, initialization and provider schema validation. Across 267 starters, **558 mock-plan cases passed**. Of those starters, 260 passed full-graph plans, six AKS starters passed targeted replays, and one mission-critical starter uses explicitly targeted plans. The reusable template received static checks. The audit records each tested input hash, provider version, warning and excluded address. [Per-root results](terraform-audit.json) |
| Terraform example inputs | **91/91** passed input-only plans against the actual variable declarations. The credential-pattern scan covered 1,734 tracked Terraform files and found zero matching literals. [Example results](terraform-examples-audit.json) |
| CAF and diagnostics | **267/267** starters passed the applicable checks for tags, managed identity and diagnostic settings. 233 declare a diagnostic setting and 34 have documented exceptions. Of the 36 service-specific settings investigated, 20 have documented outcomes and 13 query the target's supported categories at deployment. Three still need an existing resource to verify. Six synthetic discovery cases and five compiled ARM regressions passed. [CAF report](../scripts/caf-scan-report.md) · [Category evidence and open rows](diagnostic-category-review.md) |
| Bicep | **304 active files** compiled, including 265 starter entry points. All 35 current JSON parameter samples and three Bicep parameter files passed structural checks. All **22 starter suites** passed. The compiler issued 108 warnings across active file invocations. Seven historical split fragments still fail standalone compilation and account for 18 more warnings. [Per-file results](bicep-audit.json) |
| .NET and local Functions | The Serverless API passed **five xUnit tests** on .NET 11, published for Linux x64 and served all six routes under Core Tools and Azurite. Eight HTTP checks covered success and invalid input. The Event Grid and Service Bus .NET 11 workers and the Event Hubs .NET 10 Premium worker published independently. The documented local OrderCreated request returned HTTP 202 and the Event Grid worker logged the expected order ID, customer and amount. The .NET 10 basic web application built and its home and health endpoints returned 200. Its SQL-backed endpoint returned 503 when started without a database. [Serverless API](../integration/serverless-api/README.md) · [Event workers](../integration/event-driven-architecture/examples/README.md) · [Refresh receipts](../STARTER_REFRESH_LOG.md) |
| Python and catalog tooling | **38 Python tests and 29 subtests** passed with the Bicep CLI enabled. Batch and chat tests exercised actual SDK calls against local HTTP servers. Azure Batch SDK authentication emitted 16 datetime deprecation warnings. The dependency checker passed. All nine architecture-inventory fixtures and the PowerShell site-coverage export tests passed. [Application and tooling results](../STARTER_REFRESH_LOG.md) |
| PowerShell, Bash, SQL and browser | PowerShell parsed 12 current and four historical scripts. Bash syntax-checked eight scripts, Node checked standalone JavaScript, and Microsoft ScriptDom parsed the Stream Analytics SQL into three batches. Local browser checks exercised the static site and chat rendering. Four older bulk monitoring scripts are archived as source text. [Monitoring migration archive](../scripts/archive/monitoring-migrations/) |
| Repository files | Checked **5,457 tracked files** and parsed 3,201 in the supported formats. There were **zero parse errors and zero unresolved local-file links**. 387 archived preview files contain 13,904 links that resolve from their byte-identical published copies. The local-file checker excludes external URLs and fragment identifiers. [File checker](../scripts/audit_repository_files.py) |

The six partial AKS plans depend on Azure-generated kubelet identity collections. Eighteen additional fixture trials on Terraform 1.13.5 and AzureRM 3.117.1 verified that overriding the cluster ID still leaves that nested collection empty. All 12 default and monitoring-off targeted replays passed. The per-root results list excluded role assignments and outputs. [Terraform mock behavior](https://developer.hashicorp.com/terraform/language/tests/mocking#repeated-blocks-and-nested-attributes)

Three historical diagram replay checks differ from their frozen outputs. Team-review and team-next-ten detected changed sources. Container-apps-icon produced different bytes and passed its 485 package link checks. Review current source and labels before publishing a replacement package.

## Repeat the checks

Use Python 3.10 or later, PowerShell 7, Terraform 1.13.5, Bicep CLI 0.49.2 and .NET SDKs 10.0.405 and 11.0.101. Run from the repository root. Write fresh reports to a working directory before replacing reviewed evidence.

```powershell
python -m pip install PyYAML requests markdown-it-py Pillow pytest python-hcl2==7.3.1
python scripts/audit_repository_files.py --output files-local.json
python scripts/audit-terraform.py --terraform terraform --jobs 4 --output terraform-local.json
python scripts/audit-terraform-examples.py --terraform terraform --output examples-local.json
python scripts/audit-bicep.py --bicep bicep --jobs 4 --report bicep-local.json
python scripts/test-architecture-inventory.py
python scripts/reconcile-architecture-inventory.py --report inventory-drift.json
./scripts/caf-scan.ps1 -FailOnGap -OutputPath caf-local.md
./scripts/test-site-coverage-export.ps1
./scripts/check-catalog-coverage.ps1 -OutputPath catalog-links-local.md
dotnet build web/basic-web-application/examples/BasicWebApp.csproj
dotnet test integration/serverless-api/tests/dotnet/ServerlessApi.Tests.csproj
```

Install the example dependencies in a Python virtual environment before running the application and tooling suites.

```powershell
python -m pip install -r ai-ml/azure-openai-chat-baseline/examples/requirements.txt -r compute/batch-processing-azure-batch/examples/requirements.txt -r data/real-time-analytics-stream-analytics/examples/requirements.txt
$env:BICEP_CLI = (Get-Command bicep).Source
python -m pytest -q scripts/tests ai-ml/azure-openai-chat-baseline/examples/tests compute/batch-processing-azure-batch/examples/tests data/real-time-analytics-stream-analytics/examples/tests
```

The Terraform checker accepts a read-only provider mirror via `--plugin-dir` and repeatable `--root` arguments. Its exit status calls out partial mock coverage. The Bicep report preserves standalone fragment failures, and the catalog link checker returns a failure while unresolved links remain. [Starter validation checklist](../STARTER_VALIDATION.md) · [Work log](../STARTER_REFRESH_LOG.md)

## Service lifecycle and decisions

[Component lifecycle review](component-lifecycle-review.md) records the .NET, Node.js, Spark, OS image and SDK upgrades, plus service retirement and tenant restrictions. [Active backlog](../BACKLOG.md) lists the model deployment choices, resource IDs and historical citations that need owner input.
