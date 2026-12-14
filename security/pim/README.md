# Privileged Identity Management (PIM)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

**Pattern #269** | Category: `security` | CAF-compliant

## Overview

Supporting infrastructure for Microsoft Entra Privileged Identity Management (PIM). PIM itself is a Microsoft Entra ID feature configured via the portal/API (not directly ARM-deployable), but its supporting Azure infrastructure — audit log archival, Key Vault for break-glass credentials, and a dedicated monitoring workspace — is fully IaC-managed.

## What is PIM?

Microsoft Entra PIM provides:
- **Just-in-time (JIT) access**: Users request elevated roles only when needed, for a limited time
- **Approval workflows**: High-privilege role activations require approver sign-off
- **MFA enforcement**: Activation requires MFA regardless of Conditional Access
- **Audit trail**: All activations, approvals, and denials are logged
- **Access reviews**: Periodic reviews to validate who still needs privileged access

## Architecture

```
PIM-eligible Users → Entra ID PIM (JIT activation request)
                           ↓ (approval + MFA)
              Elevated role assignment (time-bounded)
                           ↓
              Azure Resources (subscription/RG scope)
                           ↓
              PIM Audit Logs → Log Analytics → SIEM

Supporting Infrastructure:
- Log Analytics (365-day retention for compliance)
- Storage (GRS, audit log archival)
- Key Vault (break-glass credentials, purge-protected)
- User-Assigned Identity (break-glass automation)
```

## Source

[Privileged Identity Management documentation](https://learn.microsoft.com/en-us/azure/active-directory/privileged-identity-management/pim-configure)

## Resources Deployed

| Resource | Name Pattern | Notes |
|----------|-------------|-------|
| Resource Group | `rg-pim-dev` | |
| Log Analytics | `law-pim-dev` | 365-day retention (compliance) |
| Storage (Audit Archive) | `stpimauditdev` | GRS, TLS 1.2+, public blob access off |
| Key Vault | `kv-pim-dev` | Access-policy authorization, public access disabled, purge protection, 90-day soft delete |
| User-Assigned Identity | `uid-pim-breakglass-dev` | Break-glass automation identity |

## CAF Compliance

- ✅ All 6 mandatory tags (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification=Internal)
- ✅ Managed identity: SystemAssigned on Storage, UserAssigned break-glass identity
- ✅ Diagnostic settings: Storage → Log Analytics, Key Vault → Log Analytics (audit events)
- ✅ CAF naming convention: prefix-workload-environment

## Usage

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="environment=prod" -var="owner=security-team"
terraform -chdir=terraform apply
```

After deploying infrastructure, configure PIM in the Azure portal:
1. Navigate to **Microsoft Entra ID > PIM > Azure Resources**
2. Assign eligible role settings with JIT and MFA requirements
3. Configure access reviews for privileged roles
4. Connect Entra ID audit logs to the Log Analytics workspace

## Notes

- PIM role assignment policies (`Microsoft.Authorization/roleManagementPolicies`) are configurable via the azurerm provider `azurerm_role_management_policy` resource or ARM template at subscription scope
- 365-day retention on Log Analytics meets most compliance requirements (ISO 27001, SOC 2, PCI DSS)
- Break-glass identity provides emergency access when PIM or MFA is unavailable

## AVM compatibility

**Bicep.** The original Bicep entry point does not deploy Microsoft.Authorization/roleEligibilityScheduleRequests.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Authorization/roleEligibilityScheduleRequests.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.47 | $14.30 | $171.58 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
