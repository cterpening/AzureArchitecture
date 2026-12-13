# Azure Traffic Manager

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Azure Traffic Manager with Priority routing across two App Service instances in different regions (East US 2 primary, West US 2 secondary). Provides DNS-based global load balancing with health probing, automatic failover, and support for Priority, Weighted, Performance, and Geographic routing methods.

## Source

[Azure Traffic Manager overview](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-overview)

## Route one hostname to two existing Application Gateways

All four implementations can deploy the DNS and health-monitoring portion of Microsoft's multiregion design. Supply the public IP resource IDs of two existing regional Application Gateways. The profile then uses priority 1 for the primary gateway and 2 for the standby. Both endpoints carry weight 100. Priority mode chooses the highest-priority healthy endpoint. [Multiregion load balancing](https://learn.microsoft.com/en-us/azure/architecture/high-availability/traffic-manager-application-gateway)

1. Give each gateway's public IP a DNS label. Configure an HTTPS listener for the same public hostname on both gateways, install the corresponding certificate, and serve HTTP 200 at the health path when the regional backend is ready. Permit the Azure Traffic Manager probes through regional access controls. The probe sends the listener's `Host` header. Client TLS validation still needs a separate check. [Endpoint requirements](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-endpoint-types) · [Endpoint monitoring](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-monitoring)
2. Choose one infrastructure implementation. In Terraform, set `gateway_origins` as below and choose a globally unique `profile_name`. For Bicep, use `gatewayOrigins`; the parameter file includes the corresponding fields. Supply your actual resource IDs and listener hostname. [Bicep example](bicep/gateway-origins.bicepparam)

```hcl
gateway_origins = {
  primary_public_ip_id   = "/subscriptions/<subscription-id>/resourceGroups/east/providers/Microsoft.Network/publicIPAddresses/east-pip"
  secondary_public_ip_id = "/subscriptions/<subscription-id>/resourceGroups/west/providers/Microsoft.Network/publicIPAddresses/west-pip"
  listener_host          = "shop.example.org"
  probe_path             = "/ready"
  probe_port             = 443
  dns_ttl                = 30
}
```

3. After checking both endpoints are healthy, point the public hostname's CNAME at the Traffic Manager FQDN output in the authoritative DNS zone. For a zone apex hosted in Azure DNS, use a supported alias record. Verify the hostname resolves through the profile and complete an HTTPS request that validates the public hostname and certificate.

Gateway mode provisions the profile and configures its two public IP endpoints. The regional gateways, WAFs, application tiers, certificates and authoritative DNS zone are owned separately. On existing Terraform state, switching from the default App Service mode plans removal of the two managed apps and service plans. Use a distinct profile and state for a staged cutover if those apps still serve traffic. Bicep incremental deployments leave previously deployed apps and plans running until their owner retires them.

The existing App Service example defaults to B1 plans. Microsoft requires Standard or higher to register Web Apps as Traffic Manager Azure endpoints. For a working App Service deployment, set Terraform’s `app_service_sku = "S1"` or Bicep’s `appServiceSku = 'S1'`. Both regional plans use the chosen SKU and incur its charges. The gateway option creates neither plan. [Microsoft endpoint requirements](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-endpoint-types#web-apps-as-endpoints)

### Verify regional failover

From this starter directory, run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate` and `terraform -chdir=terraform test`. Use `AVM_Terraform` as the directory for the module variant. Run `python bicep/tests/validate.py` with a snapshot-capable Bicep CLI on PATH. The tests evaluate the untouched App Service template and the gateway template in both Bicep variants. The gateway fixture models a failed primary, a cached primary response, expiry and cutover, and restoration after the secondary answer expires. [DNS timeline test](bicep/tests/validate.py)

In a nonproduction environment, record the endpoint monitor status, DNS answers from a recursive resolver and the serving region returned by a representative request before, during and after a controlled regional backend failure. Allow for probe aggregation and DNS caching. When every enabled endpoint is degraded, Traffic Manager considers all enabled endpoints eligible. An offline timeline cannot establish real failover time. [Traffic Manager failover and recovery](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-monitoring#endpoint-failover-and-recovery)

## Category

`networking`

## Status

`implemented`

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-tm-dev                                                │
│                                                                           │
│  Traffic Manager Profile: tm-profile-dev-sandbox                         │
│   FQDN: tm-profile-dev-sandbox.trafficmanager.net                        │
│   Routing: Priority   Health probe: HTTPS /health every 30s              │
│                                                                           │
│   ├─ Endpoint 1 (Priority=1): app-tm-primary-dev.azurewebsites.net       │
│   │   App Service Plan: plan-tm-primary-dev (Linux B1, eastus2)          │
│   │   App: app-tm-primary-dev (HTTPS, SystemAssigned identity)           │
│   │                                                                       │
│   └─ Endpoint 2 (Priority=2): app-tm-secondary-dev.azurewebsites.net     │
│       App Service Plan: plan-tm-secondary-dev (Linux B1, westus2)        │
│       App: app-tm-secondary-dev (HTTPS, SystemAssigned identity)         │
└──────────────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| App Service Plan (primary) | `plan-{workload}-primary-{env}` | Linux B1, eastus2 |
| App Service (primary) | `app-{workload}-primary-{env}` | HTTPS, system identity |
| App Service Plan (secondary) | `plan-{workload}-secondary-{env}` | Linux B1, westus2 |
| App Service (secondary) | `app-{workload}-secondary-{env}` | HTTPS, system identity |
| Traffic Manager Profile | `{profile_name}` | Global, DNS-based |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- `profile_name` must be globally unique (used as DNS label)
- App Service names must be globally unique

## Usage

### Terraform

```bash
cd networking/traffic-manager/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example -var='app_service_sku=S1'
terraform apply -var-file=terraform.tfvars.example -var='app_service_sku=S1'
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az deployment group create \
  --resource-group rg-tm-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=tm profileName=my-unique-tm-profile appServiceSku=S1
```

## Customization

- Change `routing_method` to `Weighted` for gradual traffic shifting (blue/green)
- Change to `Performance` to route users to the lowest-latency endpoint
- Change to `Geographic` for data sovereignty routing
- Add more endpoints by adding `azurerm_traffic_manager_azure_endpoint` resources
- Add external endpoints for on-premises or third-party origins

## Operational Considerations

- Traffic Manager uses DNS TTL (30s default) — failover is not instantaneous
- Health probe path `/health` must be implemented in the application
- Monitor endpoint health via Azure Portal → Traffic Manager → Endpoints tab
- Use Nested profiles for complex routing (e.g., geo + weighted combined)

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.82 | $24.82 | $297.84 |
| Including example usage | $1.27 | $38.62 | $463.44 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- ~\$0.36/million DNS queries
- ~\$0.54/health check endpoint/month (for basic monitoring interval)
- Endpoints: first 5 are included; beyond that ~\$0.012/endpoint/month

## Security Considerations

- Traffic Manager is DNS-based — does not proxy traffic, no WAF capability
- Combine with Azure Front Door or Application Gateway WAF for WAF protection
- Use HTTPS endpoints and valid TLS certificates on all backends
- Managed identity on App Services enables credential-less access to Azure resources

## Known Gaps / Post-Deploy Steps

- Health probe endpoint (`/health`) must be implemented in application code
- Custom domain mapping not included — add `azurerm_app_service_custom_hostname_binding`
- TLS certificates not included — use App Service Managed Certificates post-deploy

## Next Steps

- Add custom domain binding to Traffic Manager profile
- Implement nested profile for geo + priority combined routing
- Add App Insights to both apps for correlated end-to-end monitoring

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-trafficmanagerprofile 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-network-trafficmanagerprofile/azurerm/0.2.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/traffic-manager/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/trafficmanagerprofile 0.4.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/trafficmanagerprofile/0.4.0/avm/res/network/trafficmanagerprofile). The module enables the profile, leaves Traffic View disabled and sets the maximum number of returned answers to one unless the original profile supplies other values.
