# API Gateway with Azure Application Gateway

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

This pattern provides a secure, scalable API gateway using Azure Application Gateway (WAF v2) as the public entry point combined with Azure API Management for full API lifecycle management. It solves the common microservices problem of exposing multiple backend services through a single, protected endpoint with SSL termination, Layer 7 routing, WAF inspection, and centralized API policy enforcement.

**Source**: [API Gateway for Microservices](https://learn.microsoft.com/en-us/azure/architecture/microservices/design/gateway)

**Category**: integration

**Status**: Implemented ✅

---

## Architecture

Inbound HTTPS traffic hits a Standard-IP public endpoint, passes through the Application Gateway's OWASP 3.2 WAF, routes to Azure API Management (internal VNet mode), and from there to backend services isolated in a private subnet. All traffic is encrypted in transit; secrets and certificates live in Key Vault accessed via managed identity.

### Core Components

- **Azure Application Gateway (WAF v2)**: Layer 7 load balancer, SSL termination, WAF, and URL/host-based routing
- **Azure API Management**: API lifecycle management, developer portal, policy enforcement, and analytics
- **Virtual Network (3-subnet)**: Isolation between gateway, APIM, and backend services
- **Azure Key Vault**: SSL certificates and secrets, accessed via managed identity
- **Log Analytics + Application Insights**: Unified monitoring and distributed tracing

### Key Design Decisions

- WAF in Prevention mode by default — switch to Detection while tuning, then back to Prevention for production
- APIM deployed in Internal VNet mode — only reachable through Application Gateway, not directly from internet
- User-assigned managed identity on APIM for Key Vault access — no connection strings or keys in config
- HTTP-only listener in the starter template — HTTPS requires a real certificate; see examples/README.md for SSL wiring

---

## Deployed Resources

| Resource | Type | Purpose |
|----------|------|---------|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container for all resources |
| Virtual Network | `Microsoft.Network/virtualNetworks` | Isolated network with 3 subnets |
| App Gateway NSG | `Microsoft.Network/networkSecurityGroups` | HTTP/HTTPS + GatewayManager port rules |
| APIM NSG | `Microsoft.Network/networkSecurityGroups` | Restricts APIM to App Gateway + Backend sources |
| Public IP | `Microsoft.Network/publicIPAddresses` | Static Standard IP for Application Gateway |
| Application Gateway | `Microsoft.Network/applicationGateways` | WAF v2 L7 load balancer |
| API Management | `Microsoft.ApiManagement/service` | API gateway and developer portal |
| User-Assigned Identity | `Microsoft.ManagedIdentity/userAssignedIdentities` | APIM identity for Key Vault access |
| Key Vault | `Microsoft.KeyVault/vaults` | Certificates and secrets |
| Private DNS Zone | `Microsoft.Network/privateDnsZones` | Internal APIM name resolution |
| Log Analytics Workspace | `Microsoft.OperationalInsights/workspaces` | Centralized logging |
| Application Insights | `Microsoft.Insights/components` | Application performance monitoring |

---

## Prerequisites

- Azure subscription with Contributor or equivalent role
- [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) >= 2.50
- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.5 (for Terraform deployment)
- [Bicep CLI](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/install) (for Bicep deployment)
- SSL certificate (PFX format) if enabling HTTPS listener — see examples/README.md

---

## Deployment

### Using Terraform

```bash
cd integration/api-gateway-application-gateway/terraform

cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars — at minimum set resource_group_name and apim_publisher_email

terraform init
terraform validate
terraform plan
terraform apply
```

> **Note**: APIM deployments take 20–30 minutes. Application Gateway takes 5–10 minutes.

### Using Bicep

```bash
# Create resource group
az group create --name rg-api-gateway-dev --location eastus

cp bicep/parameters.example.json bicep/parameters.json
# Edit bicep/parameters.json with your values

az deployment group what-if \
  --resource-group rg-api-gateway-dev \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.json

az deployment group create \
  --resource-group rg-api-gateway-dev \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.json
```

---

## Configuration

### Key Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `resource_group_name` | Resource group name (required) | *(required)* |
| `project_name` | Naming prefix for resources | `api-gateway` |
| `environment` | `dev`, `staging`, or `prod` | `dev` |
| `location` | Azure region | `East US` |
| `app_gateway_sku_name` | Application Gateway SKU (WAF_v2 only) | `WAF_v2` |
| `app_gateway_capacity` | Instance count (1–32) | `2` |
| `apim_sku_name` | APIM SKU: `Developer`, `Standard`, `Premium` | `Developer` |
| `apim_publisher_name` | APIM publisher display name | `API Publisher` |
| `apim_publisher_email` | APIM publisher email (required) | `admin@contoso.com` |
| `vnet_address_space` | VNet address space | `["10.0.0.0/16"]` |
| `app_gateway_subnet_cidr` | App Gateway subnet CIDR (/24 min) | `10.0.1.0/24` |
| `apim_subnet_cidr` | APIM subnet CIDR (/29 min) | `10.0.2.0/24` |
| `backend_subnet_cidr` | Backend services subnet CIDR | `10.0.3.0/24` |
| `waf_mode` | `Detection` or `Prevention` | `Prevention` |
| `log_retention_days` | Log retention in days (30–730) | `30` |
| `tags` | Additional resource tags | `{}` |

### Common Customizations

**Enable HTTPS listener**: Add an `ssl_certificate` block to `terraform/app-gateway.tf`, upload the PFX to Key Vault, then add an `https-listener` and routing rule. Full example in `examples/README.md`.

**Switch APIM SKU for production**: Change `apim_sku_name = "Standard"` in `terraform/terraform.tfvars`. Use `"Premium"` for multi-region or zone-redundant deployments.

**Switch WAF to Detection mode for initial tuning**: `waf_mode = "Detection"` — review logs, add exclusions for false positives, then switch back to `"Prevention"`.

**Adjust auto-scaling**: WAF v2 supports auto-scale when `capacity` is omitted; set `autoscale_configuration` block in `terraform/app-gateway.tf` instead.

---

## Operational Considerations

- **Scaling**: Application Gateway auto-scales 1–32 instances; APIM Premium supports auto-scale, Standard/Developer require manual scaling
- **High Availability**: Deploy minimum 2 App Gateway instances across availability zones; APIM Premium supports multi-region
- **Disaster Recovery**: RTO ~15–30 minutes (re-deploy via Terraform, restore Key Vault certs, update DNS); RPO = 0 (no stateful data)
- **Key Metrics to Monitor**: App Gateway capacity units, backend health, WAF block rate, APIM API success/error rate, response latency
- **Certificate Rotation**: Upload new PFX to Key Vault → update App Gateway listener certificate reference → verify TLS → archive old cert

---

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $10.36 | $314.98 | $3,779.81 |
| Including example usage | $10.74 | $326.55 | $3,918.65 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- **Estimated Cost (Dev, Developer APIM)**: ~$250–400/month
- **Estimated Cost (Prod, Standard APIM)**: ~$900–1,200/month
- **Cost Drivers**: Application Gateway WAF v2 capacity units (~$0.25/hr fixed + ~$0.008/hr per CU) and APIM SKU (Developer $50/mo, Standard $750/mo)
- **Optimization Tips**:
  - Use Developer SKU for non-production APIM (not SLA-backed)
  - Start with Standard_v2 if WAF is not required — upgrade later
  - Purchase reserved capacity for 30–50% savings on predictable workloads
  - Monitor capacity unit utilization; scale down minimum instances after hours

---

## Security Considerations

- **Identity**: User-assigned managed identity on APIM with `Key Vault Secrets Officer` role — no connection strings in config
- **Network**: Three-tier subnet isolation; NSGs enforce least-privilege traffic; APIM accessible only from App Gateway subnet
- **Secrets**: All certificates and backend URLs stored in Key Vault; soft delete + purge protection enabled; network ACLs deny public access
- **Encryption**: TLS 1.2 minimum policy; end-to-end HTTPS when SSL configured on App Gateway
- **WAF**: OWASP 3.2 rule set in Prevention mode; protects against SQL injection, XSS, CSRF, protocol attacks

### CAF Compliance

| Pillar | Score | Notes |
|--------|-------|-------|
| Security | 82% | WAF + managed identity + KV; gaps: mTLS between App GW and APIM, no DDoS Standard |
| Reliability | 75% | Multi-instance App GW; gaps: single-region, no multi-region APIM |
| Operational Excellence | 80% | Diagnostics on all resources, IaC; gaps: no alert rules defined |
| Performance Efficiency | 78% | WAF v2 auto-scale capable; gaps: no auto-scale configured in base template |
| Cost Optimization | 70% | Developer APIM default; gaps: no reserved capacity guidance, no cost alerts |

---

## Known Gaps

- [ ] HTTPS listener not pre-wired — requires a PFX certificate; see `examples/README.md`
- [ ] No mTLS between Application Gateway and APIM backend
- [ ] No Azure DDoS Standard protection (significant cost; recommended for production)
- [ ] No Azure Front Door integration for multi-region/CDN scenarios
- [ ] APIM internal VNet mode only — no external mode option in base template
- [ ] No WAF custom rules or exclusions pre-configured
- [ ] No auto-scale configuration block (capacity is fixed at `var.app_gateway_capacity`)
- [ ] No Private Link integration for backend services

---

## Next Steps

- [ ] Upload SSL certificate to Key Vault and enable HTTPS listener
- [ ] Enable auto-scale on Application Gateway (replace static `capacity` with `autoscale_configuration`)
- [ ] Add Azure DDoS Standard protection for production
- [ ] Configure APIM policies: rate limiting, JWT validation, request/response transformation
- [ ] Import backend APIs via OpenAPI specs into APIM developer portal
- [ ] Define Log Analytics alert rules for WAF blocks, backend health failures, latency thresholds
- [ ] Review and apply CAF assessment recommendations from `CAF_ASSESSMENTS/`

---

## References

- [API Gateway Pattern for Microservices](https://learn.microsoft.com/en-us/azure/architecture/microservices/design/gateway)
- [Azure Application Gateway Documentation](https://learn.microsoft.com/en-us/azure/application-gateway/)
- [Azure API Management Documentation](https://learn.microsoft.com/en-us/azure/api-management/)
- [Web Application Firewall on Application Gateway](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/ag-overview)
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/)
- [CAF Naming Conventions](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-naming)
- [CAF Resource Abbreviations](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-apimanagement-service 0.10.0](https://registry.terraform.io/modules/Azure/avm-res-apimanagement-service/azurerm/0.10.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/api-gateway-application-gateway/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/api-management/service 0.16.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/api-management/service/0.16.0/avm/res/api-management/service). The module sets the minimum management API version to 2021-08-01 unless configured otherwise. It retains the developer portal on supported SKUs, the original gateway networking, and Azure's service-managed TLS cipher configuration.
