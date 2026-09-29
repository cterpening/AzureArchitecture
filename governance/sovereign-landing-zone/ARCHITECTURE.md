# Architecture — Azure Sovereign Landing Zone

## Overview

The Azure Sovereign Landing Zone provides a compliant cloud environment for government, defense, and highly regulated industries. It enforces data residency, encryption, audit, and access controls required by frameworks like FedRAMP, ITAR, and GDPR through a combination of Azure Policy, dedicated audit logging, and customer-managed encryption keys.

## Architecture Diagram

```
┌────────────────────────────────────────────────────────────────────┐
│  Azure Government / Sovereign Cloud                                │
│                                                                    │
│  Management Group (Sovereign Tenant)                               │
│  └── Policy: Allowed Locations [usgovvirginia, usgovtexas, ...]   │
│  └── Policy: Require CMK encryption                               │
│  └── Policy: Require HTTPS only on storage                        │
│                                                                    │
│  Subscription: sovereign-prod                                      │
│  └── Resource Group: rg-sovereign-lz-prod                         │
│       ├── Log Analytics: log-sovereign-lz-prod (365d)             │
│       │    └── Audit logs from all resources                      │
│       │    └── Activity logs (90d default + 365d custom)          │
│       │                                                            │
│       └── Key Vault Premium: kv-sovereign-lz-prod                 │
│            ├── CMK keys for storage/disk encryption               │
│            ├── Purge protection: enabled (90d)                    │
│            └── RBAC: Key Vault Crypto Officer role                │
└────────────────────────────────────────────────────────────────────┘
```

## Sovereign Guardrails

| Guardrail | Mechanism |
|---|---|
| Data residency | Azure Policy — allowed locations |
| Encryption at rest | CMK via Key Vault Premium + HSM |
| Audit logging | Log Analytics 365-day retention |
| Access control | Azure RBAC + PIM (eligible assignments) |
| Network | Private endpoints, no public access |
| Regulatory compliance | Defender for Cloud regulatory compliance |

## Compliance Frameworks

| Framework | Coverage |
|---|---|
| FedRAMP High | Azure Government + WAF controls |
| ITAR | US Gov regions + CMMC 2.0 |
| GDPR | EU regions + data residency policies |
| ISO 27001 | Global (any region) |

## Key Vault Configuration

- **Premium SKU**: HSM-backed keys for FIPS 140-2 Level 3
- **Purge protection**: Enabled — vault survives 90 days post soft-delete
- **Soft delete retention**: 90 days
- **Disk encryption**: Enabled — supports Azure Disk Encryption

## References

- [Microsoft Cloud for Sovereignty](https://learn.microsoft.com/en-us/industry/sovereignty/cloud-for-sovereignty)
- [Azure Sovereign Landing Zone](https://learn.microsoft.com/en-us/azure/governance/landing-zones/sovereign-landing-zone-overview)
- [FedRAMP on Azure](https://learn.microsoft.com/en-us/azure/compliance/offerings/offering-fedramp)
