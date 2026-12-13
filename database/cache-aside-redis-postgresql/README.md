# Cache-aside with Azure Managed Redis and PostgreSQL

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

An App Service API serves per-caller catalog items. PostgreSQL Flexible Server holds the authoritative values. Reads fill Azure Managed Redis on demand. Each committed write records which key to invalidate so an operator can recover missed invalidations after a process restart. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/cache-aside-azure-managed-redis-postgresql) · [Architecture and operating limits](ARCHITECTURE.md)

## Local validation

Run the following from this directory with Bash, Python 3.12, Docker, Terraform 1.7+ and the Bicep CLI with snapshot support. The Terraform and Bicep suites exercise the default private deployment, the reduced-cost configuration and an invalid administrator. The local fixtures use synthetic values and loopback ports.

```bash
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep

python3.12 -m venv .venv
source .venv/bin/activate
python -m pip install -r app/requirements.txt
fixture_password="$(openssl rand -hex 16)"
pg_fixture="$(docker run -d --rm -p 127.0.0.1::5432 -e POSTGRES_PASSWORD="$fixture_password" postgres:17-alpine)"
redis_fixture="$(docker run -d --rm -p 127.0.0.1::6379 redis:8-alpine)"
trap 'docker stop "$pg_fixture" "$redis_fixture" >/dev/null' EXIT
until docker exec "$pg_fixture" pg_isready -h 127.0.0.1 -U postgres >/dev/null 2>&1; do sleep 1; done
export TEST_POSTGRES_URL="postgresql://postgres:$fixture_password@$(docker port "$pg_fixture" 5432)/postgres"
export TEST_REDIS_URL="redis://$(docker port "$redis_fixture" 6379)"
python -m unittest discover -s tests -v
```

The four API/unit tests run without the two fixture variables. Nine integration tests use PostgreSQL and Redis to check a miss, cache hit, TTL expiry, caller isolation, commit and rollback, cache outage, replay, deletes and a racing fill. They also exercise a Redis Entra credential request failure, invalid token during cache fill and renewal failure after a database commit. The suite creates a unique schema and removes its own keys. The December 9, 2026 run used PostgreSQL 17.12 and Redis 8.12.2.

## Configure and deploy

Use an existing resource group, a unique lowercase prefix, and an Entra group that can administer the demo database. Register a single-tenant API accepting v2 access tokens. Expose the `Cache.Items.ReadWrite` application role and assign it to the intended callers. The audience input is the API application's client ID. The workload derives the item owner from the token's tenant and principal object IDs.

1. Select one IaC entry point. For Terraform, copy `terraform/terraform.tfvars.example` to `terraform/terraform.tfvars`, replace both sample object IDs and the group name, then run `terraform -chdir=terraform init`, `terraform -chdir=terraform plan` and `terraform -chdir=terraform apply`. Set `ARM_SUBSCRIPTION_ID` for AzureRM 5. For Bicep, copy `bicep/parameters.bicepparam` to a sibling file, set the same inputs and use `az deployment group create -g "$RESOURCE_GROUP" -p bicep/local.bicepparam`. Both default to East US 2. Verify regional availability, quotas and zone capacity before deployment.
2. Record the App Service name, app principal object ID and PostgreSQL hostname. Terraform outputs are `web_app_name`, `app_object_id` and `postgres_host`. Bicep outputs are `webAppName`, `appObjectId` and `postgresHost`.
3. From a host that resolves and routes to the private PostgreSQL endpoint, sign in to Azure as a member of the configured administrator group. Set `APP_NAME`, `APP_OID`, `PGHOST` and `PGUSER` from the outputs and the administrator **group display name**. Set `PGSSLROOTCERT` to a current trusted CA bundle. With `psql` installed, initialize the principal and tables. The principal gets table DML privileges inside the application database. [PostgreSQL managed identity](https://learn.microsoft.com/en-us/azure/postgresql/security/security-connect-with-managed-identity)

```bash
export PGPASSWORD="$(az account get-access-token --resource-type oss-rdbms --query accessToken -o tsv)"
export PGHOST PGUSER PGSSLROOTCERT PGSSLMODE=verify-full
psql -d postgres -v app_name="$APP_NAME" -v app_oid="$APP_OID" -f app/bootstrap.sql
unset PGPASSWORD
```

4. Release the contents of `app/` at the root of the ZIP. App Service builds the Python dependencies using Oryx. Obtain a v2 bearer access token for the registered audience with the assigned application role. Use the same principal for the three requests.

```bash
(cd app && zip -j ../catalog-api.zip *.py *.sql requirements.txt)
az webapp deploy -g "$RESOURCE_GROUP" -n "$APP_NAME" --src-path catalog-api.zip --type zip
url="https://$APP_NAME.azurewebsites.net/items/sample"
curl --fail -X PUT -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{"value":"demo"}' "$url"
curl --fail -H "Authorization: Bearer $TOKEN" "$url"
curl --fail -X DELETE -H "Authorization: Bearer $TOKEN" "$url"
```

## Recovery, costs and cleanup

Run `python replay.py --limit 100` in the deployed application's environment after a Redis or app outage. Repeat until it reports zero. The command acknowledges keys after a successful Redis delete. Applications with a replay-time objective should schedule the bounded command inside the VNet with the authorized identity. Review `cache_invalidation=pending`, `cache_fill=failed`, cache hit/miss/bypass messages and PostgreSQL connections during an outage.

Capacity charges include the S1 App Service plan, Balanced B3 Managed Redis, general-purpose PostgreSQL compute and storage, two private endpoints/DNS zones and Log Analytics ingestion. High availability is on for both data services. For a short-lived lab, `enable_high_availability=false` and `enable_monitoring=false` (Bicep `enableHighAvailability` and `enableMonitoring`) reduce charges. These settings still allocate paid compute. For Terraform use `terraform -chdir=terraform destroy` against its original state. For Bicep, remove the dedicated lab resource group after retaining any required PostgreSQL data. Release the fixture containers by exiting the local validation shell.

Azure deployment, Entra sign-in, private DNS, failover, peak fallback load and regional pricing require verification in the target environment.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-res-dbforpostgresql-flexibleserver 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-dbforpostgresql-flexibleserver/azurerm/0.3.0). After initialization, run `python scripts/avm_terraform_plans.py database/cache-aside-redis-postgresql/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/cache-aside-redis-postgresql/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cache/redis-enterprise 0.6.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cache/redis-enterprise/0.6.0/avm/res/cache/redis-enterprise).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $14.46 | $439.73 | $5,276.76 |
| Including example usage | $14.91 | $453.65 | $5,443.80 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
