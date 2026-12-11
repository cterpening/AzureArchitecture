# Enterprise application in an internal App Service Environment

A WAF_v2 Application Gateway exposes `GET /catalog` over HTTPS. The web app calls an API on the internal ASE v3 load balancer. The API reads its featured item from a private Cosmos DB container. The frontend uses a managed identity to call the API, and the API's separate identity has read access to that container. The gateway publishes only the web app. [Architecture Center enterprise deployment](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service-environment/architectures/app-service-environment-standard-deployment)

## Deploy the application

1. Prepare two distinct single-tenant Entra app registrations with application ID URIs `api://<client-id>`. Configure both to accept v2 access tokens. Expose a delegated scope on the web registration and authorize your chosen client to acquire tokens for it. Limit user or service assignments on that registration to the intended callers. The private API accepts application tokens only from the web managed identity. If the API enterprise application requires assignment, grant the web identity its application role after infrastructure deployment.
2. Prepare the public hostname and an unversioned Key Vault secret URI for a certificate covering that hostname. Supply an existing user-assigned identity with permission and network access to retrieve the certificate. Provide `name`, `listener_host`, `certificate_identity_id`, `certificate_secret_uri` and `app_registrations` to [Terraform](terraform/main.tf). [Bicep](bicep/main.bicep) uses corresponding camelCase parameters and an existing resource group. The short name must yield globally available ASE and Cosmos account names. Point the site's DNS at the gateway public IP output.
3. The plan runs both roles from [app.cjs](app.cjs). No package feed is needed at startup. The ASE private zone assigns its generated inbound addresses to the apex, wildcard and SCM names. Web access rules admit the gateway subnet, and API access rules admit the ASE subnet. Entra authentication still verifies the caller. The default route for internet egress uses Azure Firewall and permits TCP 443 to the AzureActiveDirectory service tag. The Cosmos private endpoint has its own VNet-linked DNS zone. [ASE network configuration](https://learn.microsoft.com/en-us/azure/app-service/environment/networking) · [Site access restrictions](https://learn.microsoft.com/en-us/azure/app-service/overview-access-restrictions)
4. An empty container returns `{"featured":null}`. To add the example item, run `python seed_catalog.py <data-endpoint>` on a VNet-connected runner with Azure CLI credentials that can create items in this container. Rerunning preserves an existing item. Keep that permission separate from the read-only API identity. [Cosmos DB data-plane authorization](https://learn.microsoft.com/en-us/rest/api/cosmos-db/access-control-on-cosmosdb-resources)

## Verify the path

Send a request with your caller's web-audience access token in the Authorization bearer header. Expect HTTP 200 and the stored item. Expect 401 without a valid caller token. Other paths reach the gateway's empty default backend pool. The HTTPS probe calls `/health` on the internal web hostname. It checks the private API and Cosmos service; its response contains only readiness. A missing item triggers an independent container read so that an unavailable database or container makes the probe fail. Restore the dependency and confirm the gateway reports healthy again.

The scenario implements one synchronous catalog workload. The source architecture also illustrates a Service Bus worker, SQL, Redis, a deployment runner and other application-specific dependencies. Deployment identities, real Entra tokens, public certificates, private DNS, WAF inspection and App Service Environment provisioning require a live subscription.

## Local evidence

Run the following from this directory with Bicep, Terraform, Python, Docker Compose and OpenSSL installed. Initialize the Terraform root before running its plans.

```sh
terraform -chdir=terraform test
python tests/check_deployment.py --bicep bicep
python tests/exercise.py
```

The Bicep check evaluates the deployment and two rejected configurations. The Terraform suite runs full-graph mock plans. The traffic test creates nine disposable containers on separate internal Docker networks. It uses the deployed web/API code and Microsoft's Cosmos DB emulator. Local adapters verify audience and caller identity, model App Service authentication and translate the test data-plane token to the emulator credential. Requests verify identity restrictions, private network reachability, dependency-aware health and recovery of the stored item after the database restarts.
