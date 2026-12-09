# Repository audit

On 2026-12-08 the repository was checked locally against its tracked entry points. Terraform used backend-disabled initialization and mock providers. Bicep compiled to ARM templates. Application tests used local processes and SDK test doubles. These results cover configuration, compilation and the behaviors described below. Azure deployment, permissions, live migrations, quotas, costs and regional service availability require separate verification.

## Architecture Center coverage

The Microsoft Learn Browse API and table of contents together indexed **505 distinct English pages**. The inventory records a stable ID, official URL and implementation status for each page. Of the 208 architecture or implementation scenarios, **21** have a confirmed catalog mapping and **187** remain open. Terraform entry files exist for all 21 mapped scenarios and Bicep entry files for 19. The remaining pages comprise 295 guidance articles and two navigation pages. Six of the guidance articles are also linked to starters. The 18 starter folders without a catalog ID are listed for review before writing new implementations. [Article-by-article coverage](architecture-center-coverage.md) · [Full inventory](architecture-center-inventory.json)

The existing catalog has 259 IDs across 251 folders. The separate URL health check verified 196 of its 204 supplied links after four source corrections. Eight returned HTTP 404 and 55 IDs had no source URL. Eight related official pages were verified and recorded as candidates. The inventory identifies unresolved sources and ambiguous redirects for review against the actual implementation.

## Local checks

- **Terraform.** All 268 roots passed formatting, backend-disabled initialization and schema validation. The 267 starters produced 546 successful mock-plan cases. Of these starters, 260 passed full-graph plans, six passed targeted replays after the full mocks lacked Azure-generated AKS identities, and one uses explicitly targeted plans. The scaffold received static checks. The [per-root results](terraform-audit.json) include excluded addresses, warnings, provider versions and input hashes. Shared tests exercise the workspace's default and monitoring opt-out. Starter-specific suites also exercise documented features. Terraform state address moves and changes to monitoring defaults are described in the affected starter READMEs. Existing deployments should review policy-import, credential and flow-log migration instructions before applying.
- **Terraform examples.** All 91 shipped input examples passed provider-free plans against their actual variable declarations. The check uses synthetic runtime values for explicitly documented secrets or SSH keys. The credential-pattern scan found no matching literal defaults after repairs across 26 starters. [Example results](terraform-examples-audit.json)
- **CAF and diagnostic categories.** All 267 starters passed the applicable source checks. The scan found 236 starters with diagnostic declarations and 31 with documented exceptions. The service-category review corrected confirmed scope and export problems. It records 36 remaining settings that need service-specific evidence. [CAF report](../scripts/caf-scan-report.md) · [Category review](diagnostic-category-review.md) · [Migration notes](../scripts/diagnostic-setting-scopes.md)
- **Bicep.** All 298 active files compiled, including 263 starter entry points. All 35 current JSON samples and 13 dedicated behavioral suites passed. The compiler issued 117 warnings across active files. Seven historical fragments failed standalone compilation and produced 18 further warnings. The [per-file report](bicep-audit.json) identifies each affected file and warning code. The restored [SQL security](../database/sql-database-security-module/bicep/main.bicep) and [network security](../networking/network-security-module/bicep/main.bicep) modules now have usable entry points. Historical alternate fragments are identified separately.
- **Applications and tooling.** The basic web app built on .NET 10 LTS. The Serverless API passed five xUnit cases on .NET 11.0.1, published a Linux x64 package, and served all six routes under Core Tools and Azurite. Eight live local HTTP checks covered success responses and invalid input. [Runtime and migration details](../integration/serverless-api/README.md) The local web app returned 200 from its home and health endpoints and 503 from its SQL-backed items endpoint when started without a database. Three standalone C# snippets also compiled against the referenced Worker and messaging SDKs. Thirty Python application and tooling tests and six architecture-inventory fixture tests passed. The Python suites exercised chat history scoping, Batch job lifecycle and streamed output, Event Hubs oversize-message handling, pipeline template references and validation safety. Local browser checks exercised the static site and chat rendering. The PowerShell site-coverage exporter also passed.
- **Shell and SQL.** PowerShell parsed the 12 current scripts and four historical scripts. The four [bulk monitoring migrations](../scripts/archive/monitoring-migrations/) are archived as source text after replay showed they could overwrite current Terraform settings. Bash checked eight scripts and Node checked the standalone JavaScript. Microsoft ScriptDom parsed the Stream Analytics SQL setup into three batches after a repair to view creation. A regression test also checks the weighted aggregation on unequal event counts.
- **Repository files.** The file audit enumerated 5,399 tracked files and parsed 3,179 files in its supported formats. It reported zero parse errors and zero unresolved local-file links. It checks Python syntax, JSON, YAML, CSV, XML, draw.io, images, Markdown, HTML and relative link targets. It found 13,904 link targets in 387 archived preview files that resolve from the location of their byte-identical published package. Web addresses and document fragment identifiers are outside the local-file check.
- **Historical diagram packages.** Three saved replay checks did not reproduce their frozen outputs against the current source. The team-review and team-next-ten checks detected source drift. The container-apps-icon check produced different bytes and passed all 485 package link checks. Review the current source and diagram labels before preparing a new package version. The original review receipts are preserved.

## Repeat the checks

Use Python 3.10 or later, PowerShell 7, Terraform 1.13.5, Bicep CLI 0.49.2 and .NET SDKs 10.0.405 and 11.0.101. Run from the repository root. Write fresh reports to a working directory before replacing reviewed evidence.

```powershell
python -m pip install PyYAML markdown-it-py Pillow pytest python-hcl2==7.3.1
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
python -m pytest -q scripts/tests ai-ml/azure-openai-chat-baseline/examples/tests compute/batch-processing-azure-batch/examples/tests data/real-time-analytics-stream-analytics/examples/tests
```

The Terraform checker accepts a read-only provider mirror via `--plugin-dir` and repeatable `--root` arguments. Its exit status calls out partial mock coverage. The Bicep report preserves standalone fragment failures, and the catalog link checker returns a failure while unresolved links remain. [Starter validation checklist](../STARTER_VALIDATION.md) · [Work log](../STARTER_REFRESH_LOG.md)

## Service lifecycle

The Serverless API now runs on .NET 11 isolated and provisions Linux Flex Consumption (FC1). Other starters still select retired runtimes, refer to unavailable services, or pin older SDKs. The [component lifecycle review](component-lifecycle-review.md) identifies affected source files, tenant-specific restrictions, and published support dates. The local compilation and mock-plan results above do not test Azure service availability.
