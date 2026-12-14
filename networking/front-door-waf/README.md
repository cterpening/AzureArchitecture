# Azure Front Door + WAF Global Ingress

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

The [regional private origins companion](regional-private-origins/README.md) deploys a separate Front Door Premium endpoint, two regional App Service workloads and health-based failover behind Private Link and a prevention-mode WAF.

For cacheable assets served by Front Door and an independent CloudFront distribution with release and failover tests, see [Mission-critical global content delivery](multi-cdn-content/README.md).

Implements the [Azure Front Door with Web Application Firewall](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/firewall-application-gateway) global ingress pattern — Azure Front Door Premium with WAF Prevention mode, origin health probing, HTTPS-only routing, Bot Manager rule set, custom rate-limit rules, and diagnostic logs to Log Analytics.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/firewall-application-gateway>
- **Article Title**: Azure Front Door with Web Application Firewall

## Category

`networking`

## Status

✅ implemented

## Architecture Overview

- **Azure Front Door Premium** — global anycast CDN + L7 load balancer
- **WAF Policy** (Prevention mode) — OWASP DefaultRuleSet 2.1, BotManager 1.0, custom API rate-limit rule (100 req/min)
- **Security Policy** — WAF attached to Front Door endpoint covering `/*`
- **Origin Group** — health-probed backend pool with sample-based health evaluation
- **App Service (Linux/Node 24)** — single origin backend with HTTPS-only enforcement
- **Application Insights + Log Analytics** — request tracing and WAF log analysis

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| Front Door Profile | `afd-<project>-<suffix>` | Premium SKU |
| Front Door Endpoint | `fde-<project>-<suffix>` | Anycast endpoint |
| WAF Policy | `waf<project><suffix>` | Prevention + DRS 2.1 + Bot |
| Origin Group | `og-<project>-<suffix>` | HEAD /health, 30s |
| App Service Plan | `asp-<project>-<env>-<suffix>` | Linux P1v3 |
| Web App | `app-<project>-<env>-<suffix>` | Node 24 LTS |
| Application Insights | `appi-<project>-<env>-<suffix>` | |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Azure CLI ≥ 2.50
- Terraform ≥ 1.0
- `Microsoft.Cdn`, `Microsoft.Network`, `Microsoft.Web` resource providers registered

## Usage — Terraform

```bash
cd networking/front-door-waf/terraform
terraform init
terraform plan -var="project_name=myapp" -var="environment=prod"
terraform apply -var="project_name=myapp" -var="environment=prod"
```

## Usage — Bicep

Run this example from the starter folder containing this README.

```bash
az group create --name rg-myapp-prod --location eastus
az deployment group create \
  --resource-group rg-myapp-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp environment=prod
```

## Security Considerations

- WAF in **Prevention** mode — requests matching managed rules are blocked outright
- BotManager rule set blocks known malicious bots
- Custom rate-limit rule: 100 requests/minute per source on `/api/*`
- HTTPS redirect enforced at Front Door; origin also HTTPS-only
- Diagnostic logs (access + WAF firewall) shipped to Log Analytics

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $14.57 | $443.15 | $5,317.80 |
| Including example usage | $15.06 | $457.95 | $5,495.34 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Front Door Premium: ~$35/month + $0.02/GB data transfer
- WAF policy: included in Premium SKU
- App Service P1v3: ~$140/month

## Known Gaps

- Custom domain + managed TLS certificate not configured — add `azurerm_cdn_frontdoor_custom_domain`
- Private origin (private endpoint to App Service) not configured
- Geo-filtering rule not included — add custom rule with `GeoMatch` operator

## Runtime upgrade

Set `ARM_SUBSCRIPTION_ID` or configure an explicit subscription ID for AzureRM 4. Review the plan and test deployed code and dependencies on Node.js 24 before switching traffic.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/front-door-waf/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/front-door-web-application-firewall-policy 0.3.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/front-door-web-application-firewall-policy/0.3.3/avm/res/network/front-door-web-application-firewall-policy).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cdn-profile 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-cdn-profile/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
