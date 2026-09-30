# Zero Trust Network Access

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
| Key Vault | `kv-zero-trust-dev` | Public access disabled, purge-protected |
| User-Assigned Identity | `uid-zero-trust-dev` | Workload identity (no passwords) |
| Log Analytics | `law-zero-trust-dev` | 90-day retention |

## CAF Compliance

- ✅ All 6 mandatory tags (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification=Internal)
- ✅ Managed identity: User-Assigned for workloads
- ✅ Diagnostic settings: NSG, Key Vault, Firewall → Log Analytics
- ✅ CAF naming convention: prefix-workload-environment

## Usage

```bash
terraform init
terraform plan -var="environment=prod" -var="owner=security-team"
terraform apply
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
