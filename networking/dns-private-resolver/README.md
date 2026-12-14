# Azure DNS Private Resolver

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Deploys an **Azure DNS Private Resolver** with inbound and outbound endpoints enabling hybrid DNS resolution between Azure and on-premises networks without deploying custom DNS VMs. Includes a DNS Forwarding Ruleset with conditional forwarding rules for on-premises domains.

## Architecture

For a web app that serves internet and corporate clients under the same name, the optional split-DNS configuration creates a public Front Door alias and a private Application Gateway address. The example includes a wire-level check for both DNS views. [Configure split DNS](examples/split-dns/README.md)

```
Resource Group
├── Virtual Network (10.0.0.0/16)
│   ├── snet-dns-inbound  (10.0.1.0/28) — delegated to dnsResolvers
│   └── snet-dns-outbound (10.0.2.0/28) — delegated to dnsResolvers
├── DNS Private Resolver
│   ├── Inbound Endpoint (receives DNS queries from on-prem via private IP)
│   └── Outbound Endpoint (forwards to on-premises DNS)
├── DNS Forwarding Ruleset
│   ├── Forwarding Rule (corp.contoso.com → on-prem DNS)
│   └── VNet Link (hub VNet)
└── Log Analytics Workspace
```

## CAF Compliance

| Check | Status |
|-------|--------|
| Naming convention (dnsresolver-, vnet-, log-) | ✅ |
| All 6 mandatory tags | ✅ |
| Dedicated delegated subnets | ✅ |
| DNS Forwarding Ruleset with conditional rules | ✅ |

## Usage

### Terraform

Set `ARM_SUBSCRIPTION_ID` and register `Microsoft.Network`, `Microsoft.ManagedIdentity` and, when monitoring is enabled, `Microsoft.OperationalInsights`. The native configuration pins AzureRM 5.16.0. When upgrading from 3.x, back up the state and review the 4.x and 5.x changes. If split DNS is enabled, check that the private A record and VNet link keep the same parent zone in the saved plan. [Provider upgrade guidance](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

```hcl
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=mydns" \
  -var='on_premises_dns_servers=["192.168.1.10"]' \
  -var="forwarding_domain=corp.contoso.com."
terraform -chdir=terraform apply -var="project_name=mydns"
```

### Bicep

```bash
az group create --name rg-mydns-dev --location eastus
az deployment group create \
  --resource-group rg-mydns-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=mydns forwardingDomain=corp.contoso.com.
```

## Variables

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `project_name` | string | — | Project name (lowercase alphanumeric, max 12) |
| `environment` | string | `dev` | dev / staging / prod |
| `location` | string | `eastus` | Azure region |
| `on_premises_dns_servers` | list(string) | `["192.168.1.1"]` | On-premises DNS IPs for forwarding |
| `forwarding_domain` | string | `corp.contoso.com.` | Domain name to forward (must end with `.`) |
| `log_retention_days` | number | `30` | Log Analytics retention |

## References

- [Azure DNS Private Resolver overview](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview)
- [DNS Private Resolver architecture](https://learn.microsoft.com/en-us/azure/dns/private-resolver-architecture)
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/)

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-res-network-dnsresolver 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-network-dnsresolver/azurerm/0.9.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/dns-private-resolver/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/dns-resolver 0.5.8](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/dns-resolver/0.5.8/avm/res/network/dns-resolver).

## Hybrid DNS between Azure and on-premises

Use the optional private zone, VNet links and outbound ruleset association to resolve application names from either side of an existing VPN or ExpressRoute connection. The example includes on-premises conditional forwarding and client checks in each network. [Hybrid DNS configuration and tests](examples/hybrid-dns/README.md)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $11.92 | $362.50 | $4,350.00 |
| Including example usage | $12.37 | $376.30 | $4,515.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
