# Application Gateway WAF v2

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

This pattern provisions an enterprise-grade Layer 7 Application Gateway with Web Application Firewall (WAF_v2) running OWASP 3.2 Core Rule Set in Prevention mode. It includes a dedicated virtual network and subnet, Standard public IP, User-Assigned Managed Identity for Key Vault SSL offloading, and full diagnostic logging streaming to Log Analytics.

## Existing WAF deployments

New Application Gateway WAF v2 deployments use a dedicated policy named `<gateway-name>-waf`. It applies OWASP 3.2 in Prevention mode to the entire gateway. Azure stopped accepting new inline WAF configurations on March 15, 2025.

For an existing gateway, use Azure’s WAF policy upgrade workflow to carry over its rules, exclusions and request limits. Validate the resulting policy association and traffic, then import or reconcile the policy in Terraform state. Review the Terraform plan or Bicep what-if for policy detachment or gateway replacement before applying the example. [Upgrade to an Application Gateway WAF policy](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/upgrade-ag-waf-policy).

## Source

[Azure Application Gateway WAF v2 Overview](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/ag-overview)

## Category

`web`

## Implementation Status

✅ Implemented — Terraform + Bicep

## Architecture Overview

- **Application Gateway WAF_v2** — Layer 7 load balancer with integrated WAF engine inspecting inbound HTTP/HTTPS traffic against OWASP Top 10 vulnerabilities (SQLi, XSS, RCE, etc.) in Prevention mode.
- **Virtual Network & Subnet** — Dedicated `/24` subnet strictly reserved for Application Gateway v2 instances.
- **User-Assigned Managed Identity** — Configured on the gateway to facilitate secure certificate retrieval from Azure Key Vault for TLS termination.
- **Log Analytics Workspace** — Diagnostics capture Access Logs, Firewall Logs (blocked/allowed rules), and Performance Metrics.

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Deployment container and resource lifecycle boundary |
| `azurerm_virtual_network` | Isolated virtual network container (`10.0.0.0/16`) |
| `azurerm_subnet` | Dedicated gateway subnet (`snet-agw`, `10.0.1.0/24`) |
| `azurerm_public_ip` | Static Standard Public IP for ingress traffic |
| `azurerm_user_assigned_identity` | Identity used for Azure Key Vault SSL certificate retrieval |
| `azurerm_application_gateway` | WAF v2 gateway with a gateway-wide policy association |
| `azurerm_web_application_firewall_policy` | OWASP 3.2 in Prevention mode |
| `azurerm_log_analytics_workspace` | Centralized log ingestion and SIEM/monitoring workspace |
| `azurerm_monitor_diagnostic_setting` | Diagnostic streaming for Access, Firewall, and Performance logs |

## Prerequisites

- Azure subscription
- Terraform >= 1.0 (AzureRM provider 5.16.0) or Azure CLI >= 2.45.0
- Registered resource providers: `Microsoft.Network`, `Microsoft.ManagedIdentity`, `Microsoft.OperationalInsights`, `Microsoft.Insights`

## Usage

### Terraform

```bash
cd web/app-gateway-waf-v2/terraform
terraform init
terraform plan -var="project_name=mywafgw" -var="environment=dev"
terraform apply -var="project_name=mywafgw" -var="environment=dev"
```

### Bicep

```bash
cd web/app-gateway-waf-v2/bicep
az group create --name rg-mywafgw-dev --location eastus
az deployment group create \
  --resource-group rg-mywafgw-dev \
  --template-file main.bicep \
  --parameters projectName=mywafgw environment=dev
```

## Customization

- **Capacity & Autoscaling**: Switch SKU capacity to an `autoscale_configuration` block with `min_capacity` (e.g., 2) and `max_capacity` (e.g., 10) for elastic workloads.
- **TLS Termination**: Bind an SSL certificate from Azure Key Vault to frontend port 443 using the User-Assigned Managed Identity.
- **Custom WAF Rules**: Add rate-limiting, IP allowlists/blocklists, or geo-filtering rules inside the WAF policy.
- **Backend Targets**: Add VM private IPs, App Service FQDNs, or AKS ingress controllers into the `default-backend` pool.

## Operational Considerations

- **Subnet Sizing**: Subnet requires at least a `/26` (or `/24` recommended) for private IP allocation during auto-scaling and zero-downtime maintenance updates.
- **WAF Tuning**: Review `ApplicationGatewayFirewallLog` in Detection mode prior to switching to Prevention mode to avoid false-positive blocking of valid application traffic.
- **Provisioning Time**: Application Gateway deployments typically take 5–10 minutes to provision.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $15.67 | $476.69 | $5,720.28 |
| Including example usage | $16.13 | $490.49 | $5,885.88 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- **Fixed Gateway Hour**: Billed per gateway-hour for WAF_v2.
- **Capacity Units (CU)**: Dynamic compute/bandwidth cost based on active connections, throughput, and SSL evaluations.
- **Public IP**: Standard Static Public IP billed hourly.

## Security Considerations

- **Prevention Mode**: Actively blocks malicious traffic matched against OWASP 3.2 rules.
- **User-Assigned Identity**: Grants granular RBAC permissions (e.g., Key Vault Secrets User) without storing certificate keys locally.
- **Encrypted Backend Traffic**: Backend HTTP settings are configured for end-to-end HTTPS (port 443).

## Known Gaps

- Key Vault SSL certificate association is omitted in this baseline and requires provisioning an SSL cert resource.
- Backend pool instances are left empty as placeholders for downstream application endpoints.

## Next Steps

- Provision an Azure Key Vault and associate a custom domain TLS certificate to the HTTPS listener.
- Attach backend targets (e.g., AKS internal ingress or App Service).
- Create custom WAF rules for geo-blocking and rate limiting.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-applicationgateway 0.6.0](https://registry.terraform.io/modules/Azure/avm-res-network-applicationgateway/azurerm/0.6.0). After initialization, run `python scripts/avm_terraform_plans.py web/app-gateway-waf-v2/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/app-gateway-waf-v2/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/application-gateway-web-application-firewall-policy 0.3.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/application-gateway-web-application-firewall-policy/0.3.0/avm/res/network/application-gateway-web-application-firewall-policy). The current AVM manages a dedicated WAF policy. The gateway retains its existing routing and capacity, with OWASP 3.2 in Prevention mode. Review existing WAF configuration with the Azure migration workflow before adopting a policy.
