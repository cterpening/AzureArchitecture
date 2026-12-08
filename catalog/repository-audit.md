# Repository audit

On 2026-12-08 the repository was checked locally against its tracked entry points. Terraform used backend-disabled initialization and mock providers. Bicep compiled to ARM templates. Application tests used local processes and SDK test doubles. These results cover configuration, compilation and the behaviors described below. Azure deployment, permissions, live migrations, quotas, costs and regional service availability require separate verification.

## Architecture Center coverage

The Microsoft Learn Browse API and table of contents together indexed **505 distinct English pages**. The inventory records a stable ID, official URL and implementation status for each page. Of the 208 architecture or implementation scenarios, **21** have a confirmed catalog mapping and **187** remain open. Terraform entry files exist for all 21 mapped scenarios and Bicep entry files for 19. The remaining pages comprise 295 guidance articles and two navigation pages. Six of the guidance articles are also linked to starters. The 18 starter folders without a catalog ID are listed for review before writing new implementations. [Article-by-article coverage](architecture-center-coverage.md) · [Full inventory](architecture-center-inventory.json)

The existing catalog has 259 IDs across 251 folders. The separate URL health check verified 196 of its 204 supplied links after four source corrections. Eight returned HTTP 404 and 55 IDs had no source URL. The inventory identifies unresolved sources and ambiguous redirects for review against the actual implementation.

## Local checks

- **Terraform.** See the [per-root results](terraform-audit.json) for formatting, provider versions, schema validation, mock runs, excluded resource addresses, diagnostics and input hashes. Shared tests exercise the workspace's default and monitoring opt-out. Starter-specific suites also exercise documented features. Terraform state address moves and changes to monitoring defaults are described in the affected starter READMEs. Existing deployments should review policy-import, credential and flow-log migration instructions before applying.
- **Terraform examples.** All 91 shipped input examples passed provider-free plans against their actual variable declarations. The check uses synthetic runtime values for explicitly documented secrets or SSH keys. The credential-pattern scan found no matching literal defaults after repairs across 26 starters. [Example results](terraform-examples-audit.json)
- **Bicep.** The [per-file report](bicep-audit.json) records compilation, warnings, parameter checks and behavioral suites. The restored [SQL security](../database/sql-database-security-module/bicep/main.bicep) and [network security](../networking/network-security-module/bicep/main.bicep) modules now have usable entry points. Historical alternate fragments are identified separately.
- **Applications and tooling.** The basic web app built on .NET 10 and the Functions project built on .NET 8. The Function API's four xUnit tests passed. The local web app returned 200 from its home and health endpoints and 503 from its SQL-backed items endpoint when started without a database. Three standalone C# snippets also compiled against the referenced Worker and messaging SDKs. The Python suites exercised chat history scoping, Batch job lifecycle and streamed output, Event Hubs oversize-message handling, pipeline template references and validation safety. Local browser checks exercised the static site and chat rendering. The inventory fixture suite and PowerShell site-coverage exporter passed.
- **Shell and SQL.** PowerShell parsed 16 scripts, Bash checked eight scripts and Node checked the standalone JavaScript. Microsoft ScriptDom parsed the Stream Analytics SQL setup into three batches after a repair to view creation. A regression test also checks the weighted aggregation on unequal event counts.
- **Repository files.** The file audit counts every tracked path and parses its supported formats. It checks Python syntax, JSON, YAML, CSV, XML, draw.io, images, Markdown, HTML and relative link targets. For archived previews it reports links that resolve only from their byte-identical published package. Web addresses and document fragment identifiers are outside the local-file check.
- **Historical diagram packages.** Three saved replay checks did not reproduce their frozen outputs against the current source. The team-review and team-next-ten checks detected source drift. The container-apps-icon check produced different bytes and passed all 485 package link checks. Review the current source and diagram labels before preparing a new package version. The original review receipts are preserved.

## Repeat the checks

Use Python 3.10 or later, PowerShell 7, Terraform 1.13.5, Bicep CLI 0.49.2 and .NET SDKs 10.0.405 and 8.0.428. Run from the repository root. Write fresh reports to a working directory before replacing reviewed evidence.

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

The [MariaDB starter](../database/mariadb/README.md) and [HPC Cache starter](../compute/azure-hpc-cache/README.md) describe retired Azure services. The [Serverless API](../integration/serverless-api/README.md#hosting-and-runtime-support) still uses .NET 8 on classic Linux Consumption. A supported .NET 10 migration requires a different plan. Mock plans and compilations check configuration even when a service or runtime has retired.
