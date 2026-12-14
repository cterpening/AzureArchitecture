# Azure Application Gateway v2

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #179 — WAF-enabled Application Gateway v2 for secure web application delivery.

## Overview

The starter deploys a public WAF_v2 gateway with two instances, a backend pool and OWASP 3.2 in Prevention mode. Native Terraform and both Bicep entry points also support an inspected backend. That profile routes requests from Application Gateway through Azure Firewall Standard to a private Linux VM, with an explicit return route through the same firewall. [Deployment, packet path and verification](INSPECTED_BACKEND.md)

## Existing WAF deployments

New Application Gateway WAF v2 deployments use a dedicated policy named `<gateway-name>-waf`. It applies OWASP 3.2 in Prevention mode to the entire gateway. Azure stopped accepting new inline WAF configurations on March 15, 2025.

For an existing gateway, use Azure’s WAF policy upgrade workflow to carry over its rules, exclusions and request limits. Validate the resulting policy association and traffic, then import or reconcile the policy in Terraform state. Review the Terraform plan or Bicep what-if for policy detachment or gateway replacement before applying the example. [Upgrade to an Application Gateway WAF policy](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/upgrade-ag-waf-policy).

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| VNet | `Microsoft.Network/virtualNetworks` | Gateway network |
| Public IP | `Microsoft.Network/publicIPAddresses` | Public endpoint |
| App Gateway | `Microsoft.Network/applicationGateways` | Layer 7 routing |
| WAF policy | `Microsoft.Network/ApplicationGatewayWebApplicationFirewallPolicies` | OWASP 3.2 in Prevention mode |

## References

- [Application Gateway overview](https://learn.microsoft.com/en-us/azure/application-gateway/overview)
- [WAF policy](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/ag-overview)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-applicationgateway 0.6.0](https://registry.terraform.io/modules/Azure/avm-res-network-applicationgateway/azurerm/0.6.0). After initialization, run `python scripts/avm_terraform_plans.py networking/application-gateway-v2/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/application-gateway-v2/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/application-gateway-web-application-firewall-policy 0.3.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/application-gateway-web-application-firewall-policy/0.3.0/avm/res/network/application-gateway-web-application-firewall-policy). The current AVM manages a dedicated WAF policy. The gateway retains its existing routing and capacity, with OWASP 3.2 in Prevention mode. Review existing WAF configuration with the Azure migration workflow before adopting a policy.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $15.67 | $476.69 | $5,720.28 |
| Including example usage | $16.13 | $490.49 | $5,885.88 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
