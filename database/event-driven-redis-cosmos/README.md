# Event-driven cache updates with Azure Managed Redis and Azure Cosmos DB

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

This starter implements the read and write paths in Microsoft's reference architecture. An authenticated Python API on App Service reads through Azure Managed Redis and commits writes to Cosmos DB. A separate Azure Function consumes the committed change feed and updates the cache. The API can return the previous version between a successful write and the asynchronous refresh. [Azure Architecture Center design](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/event-driven-cache-updates-azure-managed-redis-cosmos-db) · [Cache, retry and recovery contracts](ARCHITECTURE.md)

**Catalog ID** `database-event-driven-redis-cosmos` · **Category** Database · **Status** In progress. Terraform, Bicep and the Python workflow passed local checks. Azure deployment verification is pending.

| Resource | Default in both templates |
| --- | --- |
| Source | Single-region Cosmos DB for NoSQL, strong consistency, 400 shared RU/s across the `items`, `leases` and `failures` containers |
| Cache | Azure Managed Redis Balanced B3 with HA, Enterprise clustering, TLS, Entra authentication and volatile-LRU eviction |
| Networking | Private endpoints and private DNS for both data services, public access disabled on both. The Linux web and function apps share an integrated VNet subnet and S1 App Service plan. |
| Access | Each host has a system-assigned identity, a Redis database access assignment and container-specific Cosmos roles. The worker uses a dedicated storage account for its Functions host. |
| Monitoring | 30-day workspace, Application Insights, web console and Functions logs, Cosmos data-plane requests and Redis/platform metrics |
| Variations | Disable Redis HA or disable the workspace, Application Insights and exports. The change feed, private network and application authorization stay active. |

## Preview the infrastructure

The native starter requires Terraform 1.11 or later and pins AzureRM 5.16.0 and AzAPI 2.14.0. Cosmos DB local authentication stays disabled through `local_authentication_enabled = false`. The links to the Redis and Cosmos private DNS zones use their existing zone IDs. When upgrading, review a refreshed plan for the current account, private endpoints, DNS links, identity role assignments and Redis access policies. Verify private DNS resolution and the app's managed-identity access after deployment. [Provider upgrade steps](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

Use a dedicated, existing Azure resource group in the intended subscription and a globally unique, 5–12 character lowercase alphanumeric prefix beginning with a letter. Select a region with the required Redis SKU, Cosmos DB and Linux hosting capacity. The examples target Azure public cloud. The Azure principal provisioning the resources needs permission to create role assignments, Cosmos data roles and private DNS links. The Functions host storage uses its public HTTPS endpoint with managed identity. The web API and deployment endpoints also use public HTTPS.

Create a single-tenant Microsoft Entra API registration with v2 access tokens and an app role named `Cache.Items.ReadWrite`. Assign the role to the intended caller, then supply the registration's client ID as the API audience. Every request verifies the signature, issuer, audience, expiry and role before using the caller's tenant and object ID as its data partition. The registration and caller assignment are tenant prerequisites. [App roles in Microsoft Entra](https://learn.microsoft.com/entra/identity-platform/howto-add-app-roles-in-apps)

**Terraform.** Set `ARM_SUBSCRIPTION_ID` and authenticate the deployer. Copy the [sample inputs](terraform/terraform.tfvars.example) to `terraform/terraform.tfvars`, substitute the group, prefix and audience, and run from this starter directory. AzureRM provisions the resources and AzAPI creates the Redis access-policy assignments. [Terraform entry point](terraform/main.tf) · [Application hosts and identity grants](terraform/apps.tf) · [Private networking](terraform/network.tf)

```sh
terraform -chdir=terraform init
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=cache.tfplan
```

**Bicep.** Copy the [sample parameters](bicep/parameters.bicepparam) to `bicep/my.bicepparam`, replace its example values and run the following from this directory. Supply the selected resource group as `RG` in your shell. [Bicep entry point](bicep/main.bicep)

```sh
az deployment group what-if --resource-group "$RG" --parameters bicep/my.bicepparam
```

After reviewing the preview, apply the Terraform plan with `terraform -chdir=terraform apply cache.tfplan` or create the Bicep deployment with `az deployment group create --resource-group "$RG" --parameters bicep/my.bicepparam`. Choose one owner for a given prefix because both entry points use the same resource names.

## Customize the deployment

| Setting | Terraform | Bicep | Effect |
| --- | --- | --- | --- |
| Region and ownership | `location`, `tags` | `location`, `tags` | The region defaults to `eastus2`. Override the sample owner, cost center and data classification for your workload. |
| Redis availability | `enable_high_availability` | `enableHighAvailability` | Enabled by default. Turning it off reduces resilience during cache failures. |
| Monitoring | `enable_monitoring` | `enableMonitoring` | Enabled by default. A fresh deployment with this option off omits the workspace, Application Insights and diagnostic exports. |

The S1 plan, Managed Redis capacity, Cosmos RU/s and storage, private endpoints and monitoring incur charges. Cosmos data-plane diagnostic costs grow with request volume. When disabling monitoring in an existing deployment, review Terraform's planned removals or check the resources retained by incremental Bicep deployment. Preserve required telemetry before removal.

## Publish and exercise the application

Infrastructure provisioning creates two hosts. Publish the [application files](app/) after identity grants and private DNS have propagated. The checkout includes a Python 3.12 web application and a Functions v4 Cosmos trigger. Both hosts use the shared [cache update code](app/cache.py). Set `API_APP` and `FUNCTION_APP` from Terraform outputs `web_app_name` and `function_app_name`, or from Bicep outputs `webAppName` and `functionAppName`.

```sh
cd app
python -m zipfile -c ../cache-app.zip api.py cache.py function_app.py host.json replay.py requirements.txt services.py
cd ..
az webapp deploy --resource-group "$RG" --name "$API_APP" --src-path cache-app.zip --type zip
az functionapp deployment source config-zip --resource-group "$RG" --name "$FUNCTION_APP" --src cache-app.zip --build-remote true
```

Obtain a v2 bearer access token for your registered API from a caller with the assigned role. Set `TOKEN` from that caller's sign-in session. In a shell with `curl`, write an item, read it, then soft-delete it.

```sh
api_host=$(az webapp show --resource-group "$RG" --name "$API_APP" --query defaultHostName -o tsv)
url="https://$api_host/items/example"
curl --fail-with-body -X PUT "$url" -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" -d '{"value":{"name":"example"}}'
curl --fail-with-body "$url" -H "Authorization: Bearer $TOKEN"
curl --fail-with-body -X DELETE "$url" -H "Authorization: Bearer $TOKEN"
```

A successful write returns a source version. Once the worker processes the delete, a read returns HTTP 404. Observe `cache_feed_result` and `lag_seconds` in worker logs and `cache_read` in web console logs. Check the failure container and the application error rate during outages. Monitor Redis hits, misses and latency, Cosmos throttles and host failures. The starter leaves alert recipients and thresholds to the deployment owner. For cleanup, remove the dedicated test group after confirming that its source data, failure records and logs can be discarded. When Terraform owns the environment, review a destroy plan before destroying its resources.

## Local validation

From this directory, use an isolated Python 3.12 environment and install the local test dependencies. The application tests run the actual Lua script with fakeredis and Lua enabled, use the Functions SDK to index the trigger, and sign a local token for the Flask API.

```sh
python -m pip install -r tests/requirements.txt
python -m unittest discover -s tests -p test_workflow.py -v
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform validate
terraform -chdir=terraform test
bicep build bicep/main.bicep --stdout
python bicep/tests/validate.py --bicep bicep
```

On December 9, 2026, 12 Python tests, two Terraform mock plans and two Bicep snapshots passed locally with Python 3.12.13, Terraform 1.13.5, AzureRM 4.58.0, AzAPI 1.15.0 and Bicep 0.49.2. The infrastructure checks cover revision `8fcd0ec9`. The Python checks include token failure handling added in `4d7ac04f`. The application and test dependencies passed compatibility checks. Verify real Entra tokens and refresh, private DNS, Redis script permissions, change-feed checkpointing, diagnostics, quota, recovery and alert delivery in the target environment. This validation used no Azure deployment.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/event-driven-redis-cosmos/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cache/redis-enterprise 0.6.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cache/redis-enterprise/0.6.0/avm/res/cache/redis-enterprise).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-documentdb-databaseaccount 0.13.0](https://registry.terraform.io/modules/Azure/avm-res-documentdb-databaseaccount/azurerm/0.13.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.68 | $203.21 | $2,438.52 |
| Including example usage | $7.15 | $217.36 | $2,608.37 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
