# Enterprise BI on the Fabric retail warehouse

The [Direct Lake semantic model](RetailMetrics.SemanticModel/model.bim) relates products to sales lines and defines gross cents, units sold and order lines. Two read-only roles filter products by category. The active, one-directional product-to-sales relationship propagates each role filter to the raw facts. The [Power BI report](RetailOverview.Report/definition.pbir) displays all three measures by category. [Microsoft enterprise BI architecture](https://learn.microsoft.com/azure/architecture/example-scenario/analytics/enterprise-bi-microsoft-fabric)

## Publish the model and report

[The SQL Server extractor](extract_sales.py) uses AdventureWorksDW Internet sales and product/currency dimensions. Supply a half-open order-date range, one currency, a source account with SELECT permissions, and a trusted source SQL certificate. With its password provided by the secret store as `SOURCE_SQL_PASSWORD`, run `python extract_sales.py --server <source-sql-host> --username <reader> --start 2026-01-01 --end 2026-02-01 --currency USD --output sales-001.csv`. The writer reconciles the row count and gross cents with SQL window aggregates before publishing a new local file. Price is rounded to the nearest cent before multiplication and excludes discounts and taxes.

1. Follow the [Fabric Warehouse load](../warehouse/) using either the Terraform or Bicep starter. Its workspace-authorized ADLS landing container accepts a CSV in the published schema from a governed source extract. Load the four-line sample into a dedicated `RetailDW` warehouse. An enterprise SQL Server source requires a verified extraction mapping, a publisher authorized on that container and a reachable on-premises gateway or extraction host.
2. Use the Warehouse item's SQL connection name to build the model payload. The checked-in model uses an example connection. The helper sets the M source expression for the actual warehouse and emits the entire TMSL and model settings. The caller needs Fabric workspace Contributor or higher to create items. Use a new item name/workspace or inventory existing owned items before publishing. For updates, use the specific item's `updateDefinition` operation with its `definition` payload and review role membership afterward. [Semantic model REST definition](https://learn.microsoft.com/rest/api/fabric/articles/item-management/definitions/semantic-model-definition)
3. Use Azure CLI with an authenticated Fabric tenant and the target workspace ID. These PowerShell examples create the items. On HTTP 202 poll the operation ID returned in response headers to completion, then take the item ID from its result or the workspace item list. Create the report with the resulting semantic model ID. The report payload uses a service binding while the unmodified PBIR project uses a sibling model path. [Warehouse item properties](https://learn.microsoft.com/rest/api/fabric/warehouse/items/get-warehouse) · [Fabric report binding](https://learn.microsoft.com/power-bi/developer/projects/projects-report#definitionpbir)

```powershell
python package.py --output model.create.json model --endpoint <warehouse-sql-host> --database RetailDW
az rest --method post --resource https://api.fabric.microsoft.com --uri "https://api.fabric.microsoft.com/v1/workspaces/$workspaceId/semanticModels" --body '@model.create.json'
python package.py --output report.create.json report --model-id <semantic-model-guid>
az rest --method post --resource https://api.fabric.microsoft.com --uri "https://api.fabric.microsoft.com/v1/workspaces/$workspaceId/reports" --body '@report.create.json'
```

4. Configure a fixed-identity connection for the semantic model with SSO disabled. Grant that identity access to the warehouse tables and OneLake data required by Direct Lake. Leave report viewers without broad Warehouse, SQL or OneLake access. Refresh the model and share it and the report with two security groups as read-only consumers. In semantic model **Security**, assign one group exclusively to **Tools readers** and the other exclusively to **Hardware readers**. Membership in both groups grants the union. Workspace Admin, Member and Contributor bypass model RLS. Use viewers or directly shared read-only accounts for testing. [Direct Lake security](https://learn.microsoft.com/fabric/fundamentals/direct-lake-security-integration) · [Power BI RLS](https://learn.microsoft.com/fabric/security/service-admin-row-level-security)
5. Open the report as each viewer. For workbook-independent live verification, enable the tenant's Dataset Execute Queries setting and grant the test viewers Read and Build on this model. With each account signed in to Azure CLI separately, run `python verify_viewer.py --model-id <id> --category Tools` or `--category Hardware`. The script queries aggregate totals and raw order-line keys through Power BI with that user's access token. For the sample expect **5,400 cents and two lines for Tools**, **350 cents and two lines for Hardware**. Confirm a viewer with no assigned role cannot read the model. [Execute Queries API](https://learn.microsoft.com/rest/api/power-bi/datasets/execute-queries)

## Local acceptance

From this directory install Node.js, Python, and the verification dependencies.

```sh
npm ci --ignore-scripts
python -m pip install duckdb==2.0.1 jsonschema==4.26.0
python verify_model.py
python verify_report_schema.py
```

To exercise the SQL Server extraction on a local TDS server, set `FIXTURE_SQL_PASSWORD` to a disposable test password and run `docker compose -p retail-bi-extract up --build --abort-on-container-exit --exit-code-from extract`, followed by `docker compose -p retail-bi-extract down -v`. The verifier seeds six source facts, excludes a second currency and an out-of-period sale, and compares the resulting four-line file to the warehouse fixture.

The [DAX check](verify_model.py) loads the checked-in TMSL, compiles the same aggregate and detail queries used for live checks with the open-source DAX compiler, and executes the resulting queries against the staged CSV in DuckDB. An independent CSV calculation checks source cents, units, lines and individual fact visibility for each role, the union and the unrestricted model. Microsoft JSON schemas validate the report parts and settings. With the `net6.0` assemblies from Microsoft.AnalysisServices 19.120.4, run `./verify_tom.ps1 -AssemblyDirectory <directory>` to parse the model with Microsoft's Tabular Object Model. The live viewer script requires the dependencies in [warehouse/requirements.txt](../warehouse/requirements.txt). Tenant membership, service-side DAX, connection authorization, rendering and the on-premises extraction route require a live environment. [DAX compiler](https://github.com/djouallah/dax-sql) · [Tabular Object Model](https://www.nuget.org/packages/Microsoft.AnalysisServices/19.120.4)
