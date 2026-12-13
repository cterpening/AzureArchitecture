# Azure Landing Zone (Enterprise Scale)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Implements the [Azure Landing Zone (Enterprise Scale)](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/enterprise-scale/architecture) governance pattern — management group hierarchy (Landing Zone → Platform + Workloads), hub-and-spoke connectivity with Azure Firewall, centralized Log Analytics, and Azure Policy enforcement.

## Source

An optional [subscription vending companion](examples/subscription-vending/README.md) turns an approved application request into a new EA subscription or a governed existing subscription. It includes management group placement, cost alerts, tags and application-team access.

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/enterprise-scale/architecture>
- **Article Title**: Azure landing zone conceptual architecture

## Category

`governance`

## Status

✅ implemented

## Architecture Overview

- **Management Group Hierarchy** — Landing Zone root → Platform + Workloads child groups
- **Hub VNet** (10.0.0.0/16) — GatewaySubnet (/27) + AzureFirewallSubnet (/26)
- **Azure Firewall Standard** — centralized hub egress with policy enforcement
- **Policy Assignment** — built-in "Require tags on resource groups" at Workloads MG scope
- **3 Resource Groups** — connectivity, identity, management separation
- **Log Analytics** — Firewall application rule and network rule logs

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Management Group (root) | `mg-<project>-lz-<suffix>` | Landing Zone |
| Management Group (platform) | `mg-<project>-platform-<suffix>` | Platform child |
| Management Group (workloads) | `mg-<project>-workloads-<suffix>` | Workloads child |
| RG: connectivity | `rg-<project>-connectivity-<suffix>` | |
| RG: identity | `rg-<project>-identity-<suffix>` | |
| RG: management | `rg-<project>-management-<suffix>` | |
| Hub VNet | `vnet-hub-<project>-<suffix>` | 10.0.0.0/16 |
| Azure Firewall | `fw-<project>-<env>-<suffix>` | Standard SKU |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Tenant Root Group permissions (Owner or Contributor + Policy Contributor)
- `Microsoft.Network` provider registered

## Usage — Terraform

```bash
cd governance/enterprise-scale-landing-zone/terraform
terraform init
terraform plan -var="project_name=myalz" -var="environment=prod"
terraform apply -var="project_name=myalz" -var="environment=prod"
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `hub_vnet_cidr` | `10.0.0.0/16` | Hub network CIDR |
| `gateway_subnet_cidr` | `10.0.0.0/27` | ExpressRoute/VPN GW subnet |
| `firewall_subnet_cidr` | `10.0.1.0/26` | AzureFirewallSubnet |

## Security Considerations

- Azure Firewall logs all application and network rule hits to Log Analytics
- Policy assignment enforces tag governance on all workload resource groups
- Management group hierarchy enables subscription-level policy inheritance
- Firewall acts as centralized Internet break-out and east-west inspection point

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $30.12 | $916.15 | $10,993.80 |
| Including example usage | $30.57 | $929.95 | $11,159.40 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Azure Firewall Standard: ~$924/month fixed + $0.016/GB processed data
- Log Analytics: ~$2/GB ingested

## Known Gaps

- ExpressRoute/VPN Gateway not configured — add for on-premises connectivity
- Azure Policy Initiative for full CAF compliance not included
- Spoke VNets and VNet peering not included — extend per workload
- Defender for Cloud not enabled — add `azurerm_security_center_subscription_pricing`

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-ptn-policyassignment 0.2.2](https://registry.terraform.io/modules/Azure/avm-ptn-policyassignment/azurerm/0.2.2). After initialization, run `python scripts/avm_terraform_plans.py governance/enterprise-scale-landing-zone/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py governance/enterprise-scale-landing-zone/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/virtual-network 0.10.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/virtual-network/0.10.2/avm/res/network/virtual-network). The hub VNet module deploys GatewaySubnet and AzureFirewallSubnet as child ARM resources with the original resource IDs and CIDRs. Azure Firewall waits for the module.

## Cross-tenant migration pilot

The [cross-tenant workload pilot](examples/tenant-migration/README.md) stages a private blob through a disposable sidecar subscription, maps data owners and managed identities in the destination, and verifies client cutover and rollback.

## Private VM workload

[The VM workload landing-zone profile](../../reliability/availability-zones/vm-workload/README.md) binds a workload subscription to platform DNS, firewall egress, shared diagnostics and an inherited region policy. The acceptance check verifies both VNet peerings and both scale sets’ compliance states.
