# Write-through caching with Azure SQL Database and Azure Managed Redis

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

A public App Service handles authenticated reads and forwards mutations to a private Azure Function. The Function commits the Azure SQL item and a durable cache intent, updates Azure Managed Redis synchronously, then acknowledges completion. A timer retries pending intents. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/write-through-caching-azure-sql-managed-redis) · [Consistency, replay and caller isolation](ARCHITECTURE.md)

| Both infrastructure entries | Default |
|---|---|
| Data | Azure SQL Database S0 in an Entra-only logical server and Azure Managed Redis Balanced B3 with high availability, encrypted connections and key authentication disabled. |
| Networking | VNet integration for both apps. The coordinator, SQL and Redis each have a private endpoint and linked private DNS zone. Their public data endpoints are disabled. |
| Applications | One Linux S1 plan, a Python 3.12 web app, a Functions v4 app, system-assigned identities, a key-disabled host Storage account and Redis identity assignments. |
| Monitoring | Workspace, Application Insights and diagnostic exports for both apps, SQL and Redis. Disable monitoring or Redis HA independently for a reduced-cost test. |

## Preview and deploy

Use one implementation in a dedicated, existing resource group. Select an available region, a globally unique lowercase prefix, an existing Entra group to administer SQL and a single-tenant v2 API app registration. Define and assign its `Cache.Items.ReadWrite` role to callers. The deployment identity needs resource creation and role-assignment permission. Replace the example identifiers. [Terraform](terraform/main.tf) · [Terraform inputs](terraform/terraform.tfvars.example) · [Bicep](bicep/main.bicep) · [Bicep inputs](bicep/parameters.bicepparam)

1. With Terraform, set `ARM_SUBSCRIPTION_ID`, copy the example to `terraform/terraform.tfvars`, run `terraform -chdir=terraform init`, then `terraform -chdir=terraform plan`. With Bicep, copy the parameters to a sibling file and run `az deployment group what-if -g "$RESOURCE_GROUP" --parameters bicep/local.bicepparam`. Apply the selected implementation after reviewing the preview.
2. Read the `service_names` and `principal_ids` Terraform outputs or `serviceNames` and `principalIds` Bicep outputs. Set `SQL_HOST`, `API_APP`, `WORKER_APP`, `API_OBJECT_ID` and `WORKER_OBJECT_ID`. From a network that can resolve and reach the private endpoints, sign in as a member of the configured SQL administrator group. Resolve the service principals’ client IDs and execute the bootstrap with an Entra-capable `sqlcmd`. Use your client’s supported Entra login mode for `-G`. The operator needs permission to look up these two service principals.
3. Deploy the web package and the shared worker source. Core Tools must be able to reach the coordinator’s private SCM endpoint. Wait for Redis and host Storage role propagation. Run the following in Bash from the starter directory.

```bash
API_CLIENT_ID=$(az ad sp show --id "$API_OBJECT_ID" --query appId -o tsv)
WORKER_CLIENT_ID=$(az ad sp show --id "$WORKER_OBJECT_ID" --query appId -o tsv)
sqlcmd -G -S "tcp:$SQL_HOST,1433" -d catalog -b -i app/schema.sql
sqlcmd -G -S "tcp:$SQL_HOST,1433" -d catalog -b -i app/grants.sql -v ApiClientId="$API_CLIENT_ID" WorkerClientId="$WORKER_CLIENT_ID"
(cd app && zip ../web.zip api.py access.py services.py workflow.py requirements.txt)
az webapp deploy -g "$RESOURCE_GROUP" -n "$API_APP" --type zip --src-path web.zip
(cd app && func azure functionapp publish "$WORKER_APP" --python --build remote)
```

Obtain a v2 access token for your API application and assigned role. Preserve the UUID for retries of the same request. A 202 response means SQL committed and cache confirmation remains pending.

```bash
operation=$(python -c 'import uuid; print(uuid.uuid4())')
item="https://$API_APP.azurewebsites.net/items/sample"
curl --fail-with-body -X PUT -H "Authorization: Bearer $TOKEN" -H "Idempotency-Key: $operation" -H 'Content-Type: application/json' -d '{"value":"demo"}' "$item"
curl --fail-with-body -H "Authorization: Bearer $TOKEN" "$item?minimumRevision=1"
```

The SQL database, managed Redis, S1 plan and private endpoints incur charges while provisioned. Storage, monitoring and network usage can add costs. The default templates select East US 2. Confirm regional SKU availability, Redis capacity and your data residency before deployment. After draining pending intents and saving any required SQL data, use `terraform -chdir=terraform plan -destroy` with the original inputs or remove the dedicated Bicep resource group. [Azure SQL pricing](https://azure.microsoft.com/pricing/details/azure-sql-database/single/) · [Managed Redis pricing](https://azure.microsoft.com/pricing/details/managed-redis/) · [App Service pricing](https://azure.microsoft.com/pricing/details/app-service/linux/)

## Local verification

Run from the starter directory with Terraform 1.7+, a Bicep CLI supporting snapshots, Python and Docker Compose. The fixture uses a pinned Babelfish TDS/T-SQL compatibility image and real Redis, both exposed only on loopback. It creates and drops a unique test database. The same integration tests can target an existing local SQL Server by setting the TDS port and disposable SQL credentials with permission to create a test database. [Fixture](tests/compose.yaml) · [Tests](tests/test_workflow.py)

```bash
terraform -chdir=terraform init -backend=false && terraform -chdir=terraform validate && terraform -chdir=terraform test
python bicep/tests/validate.py
python -m venv .venv
source .venv/bin/activate
python -m pip install -r app/requirements.txt
export WT_TEST_SQL_USER=cachefixture WT_TEST_TDS_PORT=58433 WT_TEST_REDIS_PORT=58679
export WT_TEST_SQL_PASSWORD=$(python -c 'import secrets; print(secrets.token_hex(20))')
docker compose -p sql-cache-test -f tests/compose.yaml up -d --wait
python -m unittest discover -s tests -v
docker compose -p sql-cache-test -f tests/compose.yaml down -v
```

On December 9, 2026, three Terraform full mock plans and two evaluated Bicep snapshots plus an invalid administrator case passed. Ten Python tests covered signed tokens, forwarded identity, acknowledgement states, SQL rollback, Redis outage and recovery, idempotent retries, eviction, concurrent writes, lost acknowledgements and a racing read fill. Six used TDS and Redis together. Microsoft ScriptDom 180.154.0 parsed the schema, bootstrap and parameterized runtime SQL. Azure SQL engine behavior, Azure Functions hosting, private routing, live identity grants and cloud performance remain deployment checks.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-res-sql-server 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-sql-server/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/write-through-redis-sql/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/sql/server 0.23.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/sql/server/0.23.2/avm/res/sql/server), [avm/res/cache/redis-enterprise 0.6.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cache/redis-enterprise/0.6.0/avm/res/cache/redis-enterprise). The module writes the Default SQL connection policy and a TLS 1.2 minimum when omitted. Set connectionPolicy to its deployed value when adopting a server with a custom policy. Existing administrator principals and native auditing follow the original.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.65 | $202.37 | $2,428.42 |
| Including example usage | $7.12 | $216.58 | $2,598.99 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
