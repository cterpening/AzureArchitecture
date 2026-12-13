# Cross-tenant private access to an App Service app

A provider and a consumer deploy into separate Microsoft Entra tenants and subscriptions. Each owns a virtual network, a client VM and an independently linked private DNS zone. The provider owns the HTTPS app and controls its inbound Private Link connections. Both networks can use the same address space because requests target a private endpoint inside the caller's own network. [Architecture Center scenario](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/cross-tenant-secure-access-private-endpoints)

## Deploy and approve

1. Register the resource providers required for the resources in each subscription, including `Microsoft.Network` and `Microsoft.Web` for cross-subscription requests. Use separate authenticated sessions and Terraform state for the two deployments. Each Terraform deployment creates `rg-<name>`. Run the Bicep entry point in an existing, dedicated resource group in each subscription. Both implementations require a name and the client's SSH public key. Omit the nullable `providerApp` parameter in Bicep for the provider deployment.
2. Deploy the provider first. Choose a name that yields a globally unique App Service name. Its plan contains a real Node.js app with public ingress disabled. The local private endpoint automatically registers in `privatelink.azurewebsites.net`. Share the provider output (`provider_app` or `providerInfo`) and use its actual hostname for TLS. Preserve the tenant and site IDs.
3. In the consumer tenant, add a `request_message` of 1–140 characters to that output and pass it as `provider_app` or `providerApp`. Leave `consumer_dns_record` or `consumerDnsRecord` empty. Deploy the consumer. Share its `private_endpoint_id` or `privateEndpointId` with the provider through an authenticated channel.
4. The provider lists incoming connections on its own app and checks the consumer subscription, endpoint ID and request message against the agreed request. Approve the exact **provider-side connection resource ID** that matches the consumer endpoint. This action requires approval permissions on the provider's site. For example, with Azure CLI:

   ```sh
   az network private-endpoint-connection list --resource-group "$PROVIDER_RG" --name "$SITE_NAME" --type Microsoft.Web/sites --output json
   az network private-endpoint-connection approve --id "$REVIEWED_PROVIDER_CONNECTION_ID" --description "Approved verified consumer endpoint"
   ```

5. The provider confirms the relative app A-record name registered in its own private DNS zone. The consumer deploys again with that name as `consumer_dns_record` or `consumerDnsRecord`. Publication checks the locally observed manual connection for the exact provider site, `sites` group and `Approved` state. Each tenant's DNS record points to its own private endpoint at `10.64.1.10`. Allow for approval propagation before retrying.

## Check access and removal

From each local VM, use Run Command to resolve the actual public App Service hostname with `getent ahostsv4` and request `https://<hostname>/health` with `curl --fail`. The provider can test before approving the consumer. After approval and DNS publication the consumer should also resolve the local endpoint and receive HTTP 200. An internet-only client should receive a blocked response. The VMs have NAT egress and no public NIC address.

The provider can reject or remove the specific connection on its app. Confirm that new HTTPS requests through the consumer endpoint stop succeeding, including while the DNS record is cached. Clear `consumer_dns_record` and apply Terraform to remove its record. Bicep incremental deployments keep previously created records, so clear the parameter and remove the exact consumer record separately with `az network private-dns record-set a delete -g "$CONSUMER_RG" -z privatelink.azurewebsites.net -n "$REVIEWED_RECORD"`. Recreate a disconnected endpoint if establishing a fresh connection.

## Local verification

Run `terraform test` in the initialized [Terraform root](terraform/) and the following from this directory. The traffic option requires Node, OpenSSL on PATH and Python with `dnslib==0.9.26`.

```sh
python tests/check_connection.py --bicep bicep --traffic-test
```

The test compiles the [Bicep entry point](bicep/main.bicep) and checks both tenant graphs. Disposable service-response fixtures exercise the production DNS guard through approved, pending, rejected, disconnected and mismatched connections. Three local DNS resolvers and TLS listeners exercise actual requests to the shipped app under those states. Azure RBAC, enrollment, approval propagation, public DNS and App Service TLS need two live tenants. [App Service private endpoint documentation](https://learn.microsoft.com/en-us/azure/app-service/overview-private-endpoint)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.09 | $154.97 | $1,859.62 |
| Including example usage | $5.55 | $168.83 | $2,025.94 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
