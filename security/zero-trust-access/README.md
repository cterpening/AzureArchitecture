# Zero Trust Network Access

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

**Pattern #268** | Category: `security` | CAF-compliant

## Overview

Zero Trust network access pattern implementing the "never trust, always verify" principle. Core components: Azure Firewall Premium (IDPS, TLS inspection), NSG with explicit deny-all inbound, Key Vault with public network access disabled, and user-assigned managed identity replacing service principal passwords.

## Architecture

```
Internet → Azure Firewall Premium (IDPS + TLS inspection)
                     ↓ (allowed traffic only)
              VNet 10.0.0.0/16
              ├── AzureFirewallSubnet (10.0.0.0/26)
              ├── snet-workload (10.0.1.0/24) — NSG: deny-all + allow explicit
              └── snet-private-endpoints (10.0.2.0/24)

Key Vault: public access disabled (Private Endpoint required)
Identity: User-Assigned MSI (no passwords, no secrets in code)
Logs: NSG Flow Logs + Firewall Logs → Log Analytics
```

## Source

[Security design principles — Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/guide/security/security-start-here)

## Resources Deployed

| Resource | Name Pattern | Notes |
|----------|-------------|-------|
| Resource Group | `rg-zero-trust-dev` | |
| Virtual Network | `vnet-zero-trust-dev` | 10.0.0.0/16 |
| NSG (workload) | `nsg-workload-dev` | Deny-all inbound, allow LB:443 |
| Azure Firewall Premium | `afw-zero-trust-dev` | IDPS, TLS inspection, zone-redundant |
| Firewall Policy (Premium) | `afwp-zero-trust-dev` | Insights → Log Analytics |
| Key Vault | `kv-zero-trust-dev` | Access-policy authorization, public access disabled, purge protection |
| User-Assigned Identity | `uid-zero-trust-dev` | Workload identity (no passwords) |
| Log Analytics | `law-zero-trust-dev` | 90-day retention |

## CAF Compliance

- ✅ All 6 mandatory tags (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification=Internal)
- ✅ Managed identity: User-Assigned for workloads
- ✅ Diagnostic settings: NSG, Key Vault, Firewall → Log Analytics
- ✅ CAF naming convention: prefix-workload-environment

## Usage

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="environment=prod" -var="owner=security-team"
terraform -chdir=terraform apply
```

## Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `location` | `eastus` | Azure region |
| `environment` | `dev` | Environment tag |
| `workload` | `zero-trust` | Workload name |
| `owner` | `platform-team` | Owner tag |
| `cost_center` | `CC-001` | Cost center tag |

## Notes

- Azure Firewall Premium required for IDPS (Intrusion Detection and Prevention) and TLS inspection
- Key Vault with `public_network_access_enabled = false` requires a Private Endpoint for access (not deployed in sandbox)
- NSG explicitly denies all inbound traffic except Azure Load Balancer health probes
- User-assigned MSI eliminates service principal password management

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-network-firewallpolicy 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-network-firewallpolicy/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py security/zero-trust-access/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/firewall-policy 0.4.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/firewall-policy/0.4.0/avm/res/network/firewall-policy). Firewall threat intelligence defaults to Alert with an empty allowlist. For enabled Firewall Insights the module uses 365-day retention unless the starter specifies another value.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $50.34 | $1,531.15 | $18,373.75 |
| Including example usage | $50.79 | $1,544.98 | $18,539.71 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
