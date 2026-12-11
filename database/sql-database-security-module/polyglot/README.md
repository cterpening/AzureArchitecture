# Commerce catalog and orders

The catalog API returns flexible product documents from Azure Cosmos DB for NoSQL. The orders API retrieves catalog prices over HTTP, captures the document revision for each line and commits the complete receipt to Azure SQL Database. Retrying an order ID with the same normalized lines returns the stored price even after a product changes or is removed. Reusing the ID for different lines returns HTTP 409. A price captured at checkout is a quote. The transaction covers the receipt and all its lines in SQL. Catalog changes are independent. [Microsoft architecture](https://learn.microsoft.com/azure/architecture/databases/idea/combine-relational-nosql)

## Configure Azure

1. Supply an existing Cosmos DB for NoSQL account and an API Management instance in the SQL starter's resource group. The example works with a serverless account or with the account's default provisioned container throughput. The gateway needs its system-assigned managed identity enabled. Reserve the `commerce` Cosmos database, its `products` container and the two `commerce-*` API names. Enabling the profile on an existing SQL deployment adds these resources. Import any pre-existing objects into the corresponding Terraform addresses before adopting them.
2. Build the [image](Dockerfile) and deploy it twice on separate HTTPS container hosts, listening on port 8080. Give each its own managed identity. Configure the hosts' Microsoft Entra authentication to require a bearer token, return HTTP 401 for anonymous requests, verify issuer and audience, and allow only the gateway identity for orders and the gateway and order identities for catalog. Use distinct application registrations exposing `api://<application-id>`, with application assignment enforced or equivalent caller allowlists. Configure network reachability and private DNS from the gateway to both hosts, the order host to SQL and catalog, and the catalog host to Cosmos DB. Disable local authentication on the Cosmos account where supported by your other workloads. [App Service caller restrictions](https://learn.microsoft.com/azure/app-service/configure-authentication-provider-aad#use-a-built-in-authorization-policy) · [Gateway identity policy](https://learn.microsoft.com/azure/api-management/authentication-managed-identity-policy)
3. In either Terraform root supply `polyglot` as in the example. In either Bicep root the corresponding object fields are `cosmosAccount`, `apimService`, `catalogPrincipalId`, `catalogHost`, `ordersHost`, `catalogAppId` and `ordersAppId`. Use bare backend DNS names and application ID GUIDs. The profile grants the catalog managed identity's **object ID** Cosmos DB Built-in Data Reader at `/dbs/commerce/colls/products`. A separate publisher writes products. Create an API-scoped subscription per calling application or a subscription to a product containing the intended APIs. Protect gateway subscription keys through the caller's secret store. [Cosmos native RBAC](https://learn.microsoft.com/azure/cosmos-db/how-to-connect-role-based-access-control)
4. As database administrator run [schema.sql](schema.sql) once against the workload database. Create a contained Entra user for the order host's managed identity, for example `CREATE USER [commerce-orders-mi] FROM EXTERNAL PROVIDER;`. Grant `SELECT, INSERT` separately on `OBJECT::dbo.CommerceOrder` and `OBJECT::dbo.CommerceOrderLine` to that user. Configure the catalog host with `SERVICE=catalog`, `COSMOS_ENDPOINT=https://<account>.documents.azure.com:443/`, `COSMOS_DATABASE=commerce` and `COSMOS_CONTAINER=products`. Configure the order host with `SERVICE=orders`, `SQL_HOST=<server>.database.windows.net`, `SQL_DATABASE=<workload database>`, `CATALOG_URL=https://<catalog host>` and `CATALOG_AUDIENCE=api://<catalog application ID>`. Leave `LOCAL_TEST` unset in Azure. For user-assigned identities also set `IDENTITY_CLIENT_ID` on each host. [Managed identity access to Azure SQL](https://learn.microsoft.com/azure/azure-sql/database/authentication-aad-service-principal-tutorial)

```hcl
polyglot = {
  cosmos_account       = "commercecatalog"
  apim_service         = "commerce-gateway"
  catalog_principal_id = "00000000-0000-0000-0000-000000000003"
  catalog_host         = "catalog.example.org"
  orders_host          = "orders.example.org"
  catalog_app_id       = "00000000-0000-0000-0000-000000000004"
  orders_app_id        = "00000000-0000-0000-0000-000000000005"
}
```

Seed a product using the publisher identity, for example `{"id":"TOOL","sku":"TOOL","currency":"USD","unit_cents":1500,"attributes":{"material":"steel"}}`. With a gateway subscription key, call `GET /shop/catalog/items/TOOL` and send `{"order_id":"6a24d11d-e2d0-4d45-818f-f749306af306","lines":[{"sku":"TOOL","quantity":2}]}` to `POST /shop/orders/`. Expect HTTP 201 and a total of 3000 cents. Repeat the request for HTTP 200 and the original receipt. Read it using `GET /shop/orders/<order-id>`. API Management subscriptions authorize access to the routes. This sample provides no customer-specific order ownership model.

## Run locally

From this directory, run the following PowerShell commands in a Docker environment. The disposable database, containers and private networks are scoped by the Compose project name.

```powershell
$env:POLYGLOT_FIXTURE_PASSWORD = "T-" + [guid]::NewGuid().ToString("N") + "!a1"
docker compose -p commerce-proof up --build --abort-on-container-exit --exit-code-from proof
docker compose -p commerce-proof down -v
```

[The integration check](verify.py) uses the Linux Cosmos DB emulator, Babelfish over TDS, independently hosted services and a local HTTP proxy. It checks two simultaneous submissions, a missing product, repricing, replay and a conflicting order ID. Run `python check_gateway.py --bicep <bicep executable>` for enabled and default ARM snapshots of both roots. Run each Terraform root's `terraform test` for full mocked plans. Live acceptance requires verifying subscription enforcement, anonymous and wrong-caller denials, actual managed-identity tokens and connectivity, and running the example requests against the Azure gateway.
