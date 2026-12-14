# Protect public and internal APIs with Application Gateway and API Management

A public autoscaling WAF_v2 Application Gateway publishes `/external/*` over HTTPS. A path map sends every other public route to an empty backend pool. API Management runs in internal VNet mode and exposes two separately subscribed APIs, `external` and `internal`. Clients in the private client subnet can use API Management directly. The developer portal has no public route. This deployment includes a private App Service backend that returns the scope of an authorized status request. [Azure Architecture Center design](https://learn.microsoft.com/en-us/azure/architecture/web-apps/api-management/architectures/protect-apis)

| Client and request | Expected result |
| --- | --- |
| Public `GET /external/status` with its external API key | 200, reporting scope `external` |
| Public `GET /external/status` with no key or an internal-only key | 401 from API Management |
| Public `GET /internal/status` or a portal path | The gateway's empty sink pool returns 502 |
| Public `GET /waf-check` | 403 at the gateway |
| Private client `GET /internal/status` with an internal API key | 200, reporting scope `internal` |
| Private client using an external-only key against the internal API | 401 |
| Direct client request to the private backend | The private endpoint subnet NSG denies HTTPS from the client subnet. App Service also disables public access. |

The API Management subnet permits HTTPS from the gateway and client subnets. Its NSG preserves the API Management control plane and Azure Load Balancer health rules. The private endpoint subnet enables NSG network policies and permits inbound TCP/443 only from the API Management subnet. Its automatically registered private DNS zone resolves App Service. A second private zone scoped to the single API Management hostname resolves its internal IP. Application Gateway uses this hostname for upstream TLS and probes the built-in `/status-0123456789abcdef` endpoint. [API Management VNet requirements](https://learn.microsoft.com/en-us/azure/api-management/api-management-using-with-vnet) · [Network policies for private endpoints](https://learn.microsoft.com/en-us/azure/private-link/disable-private-endpoint-network-policy)

The WAF enforces OWASP 3.2 and Microsoft Bot Manager 1.1. An optional list of operator-selected countries adds a GeoMatch deny rule. API Management requires a subscription assigned to the particular API, limits each subscription to 60 calls per minute, and strips subscription credentials before forwarding. The backend rejects accidentally forwarded client keys. Frontend TLS uses a versionless Key Vault certificate secret with a user-assigned reader identity. Application Gateway, WAF and API Management gateway logs go to the same workspace.

## Deploy

Choose a globally unique lowercase resource prefix, a public API hostname you control, a region and a publisher contact. Import a valid exportable PFX with its chain into Key Vault. Pre-authorize a user-assigned managed identity to get the backing certificate secret. The caller needs permission to assign that identity. Supply the HTTPS secret URI without a version. The example uses Developer-tier API Management, which has no production SLA. Choose a supported production SKU and zone design for production. Azure DDoS IP Protection is configurable on the public IP and billed separately when enabled. Defender for APIs enrollment and subscription-wide policies remain operator decisions. [Application Gateway and Key Vault](https://learn.microsoft.com/en-us/azure/application-gateway/key-vault-certs) · [API Management and Application Gateway integration](https://learn.microsoft.com/en-us/azure/api-management/api-management-howto-integrate-internal-vnet-appgateway)

Deploy either entry point into a dedicated environment. Terraform creates the resource group. Bicep uses an existing group.

```bash
terraform -chdir=terraform init
terraform -chdir=terraform apply -var="name=$PREFIX" -var="location=$LOCATION" \
  -var="publisher_email=$PUBLISHER" -var="listener_host=$API_HOST" \
  -var="certificate_identity_id=$IDENTITY_ID" -var="certificate_secret_uri=$VAULT_URL/secrets/$CERT"

az deployment group create -g "$RG" -n protected-api -f bicep/main.bicep -p name="$PREFIX" location="$LOCATION" \
  publisherEmail="$PUBLISHER" listenerHost="$API_HOST" \
  certificateIdentityId="$IDENTITY_ID" certificateSecretUri="$VAULT_URL/secrets/$CERT"
```

Map the public hostname to the returned gateway public IP. Confirm the Application Gateway `app` backend pool is healthy and the private DNS record tracks API Management's actual private VIP. The `sink` pool intentionally has no targets. Use the reported client subnet for the private client. The two subscription resource IDs are outputs. A subscription administrator can retrieve each subscription's primary or secondary key using its API Management `listSecrets` action and distribute it only to clients authorized for that scope. Treat Terraform state as sensitive because the provider manages the generated keys.

For geographic blocking supply `blocked_countries` or `blockedCountries` with supported two-letter country codes. Set `enable_ip_ddos_protection` or `enableIpDdosProtection` to opt into dedicated IP protection.

## Verify

Run the table's requests from a public client and from a private client in `clients`. Use `https://$API_HOST/external/status` for the public listener. From the private client use `https://$INTERNAL_HOST/internal/status`; its certificate and private DNS must match the API Management default hostname. Pass keys in the `Ocp-Apim-Subscription-Key` header and avoid logging their values. Test both the internal DNS name and the browser-facing hostname for hostname and chain validation. Correlate WAF blocks, accepted API calls and rejected subscriptions with the appropriate logs.

The Azure trial also verifies certificate rotation, regional quotas, private network reachability, geographic decisions from known locations, throttling under load, and public/management-plane NSG behavior. Validate those before using this topology for a production workload.

From the repository root, the Terraform suite uses the real schema and full mock plans. The Bicep suite evaluates both endpoint NSGs, WAF and router bindings, private domains, per-API subscriptions and policy XML. Its optional traffic fixture uses four isolated Linux Docker networks, validated TLS between local proxies and real requests to the shipped backend. NGINX models the selected WAF path match, API-key scope and rewrites from the evaluated configurations. The fixture does not evaluate managed WAF signatures or execute the Azure API Management service. It publishes no host ports and deletes its temporary keys, containers and networks.

```bash
python scripts/audit-terraform.py --root networking/apim-internal-vnet/protected-api/terraform --output api-audit.json
python networking/apim-internal-vnet/protected-api/tests/check_api.py --traffic-test
```

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $21.24 | $646.17 | $7,754.09 |
| Including example usage | $21.70 | $660.07 | $7,920.89 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
