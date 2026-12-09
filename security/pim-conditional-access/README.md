# Privileged Identity Management + Conditional Access

## Summary

Zero-trust identity governance pattern using Azure AD PIM for just-in-time privileged access and Azure Policy for governance guardrails. Creates security groups, RBAC assignments, policy definitions, and activity log diagnostics.

## Source

[Azure AD Privileged Identity Management](https://learn.microsoft.com/en-us/azure/active-directory/privileged-identity-management/pim-configure)

## Category

`security`

## Implementation Status

✅ Implemented — Terraform + Bicep

> **Note**: PIM role eligibility assignments and Conditional Access policies require Azure AD Premium P2 and must be configured via the Azure portal or Microsoft Graph API.

## Architecture Overview

- **Azure AD Security Groups** — for privileged admins (PIM-eligible) and readonly users
- **RBAC** — Reader assigned permanently; Contributor available via PIM
- **Azure Policy** — enforces Environment tag on all resources
- **Activity Log Diagnostics** — Security, Administrative, Policy, and Alert categories

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azuread_group` (privileged-admins) | PIM-eligible group for Contributor |
| `azuread_group` (readonly-users) | Permanent Reader group |
| `azurerm_role_assignment` | Reader on RG for readonly group |
| `azurerm_policy_definition` | Custom: require Environment tag |
| `azurerm_resource_group_policy_assignment` | Enforce on target RG |
| `azurerm_monitor_diagnostic_setting` | Subscription activity logs |
| `azurerm_log_analytics_workspace` | Log sink |

## Prerequisites

- Azure AD Premium P2 (for PIM)
- Azure subscription
- Terraform >= 1.3, AzureRM 3.x and AzureAD 3.10.x. The native mock suite uses Terraform 1.13.5.

## Provider upgrade

When upgrading from AzureAD 2.x, retain both group object IDs and the existing state. Run `terraform init -upgrade` and inspect the group and role assignment plan before applying. The local tests exercise the two named security groups and the resource-group Reader grant. PIM eligibility and tenant Conditional Access still require directory administration. [AzureAD 3.10 group reference](https://registry.terraform.io/providers/hashicorp/azuread/3.10.0/docs/resources/group)

## Usage

```bash
cd security/pim-conditional-access
terraform init
terraform apply -var="project_name=myproj" -var="environment=prod"
```

## PIM Configuration (Post-Deployment)

After provisioning the groups:

1. Go to Azure Portal → Microsoft Entra ID → Identity Governance → PIM
2. Select **Azure resources** → find your subscription/RG
3. Add role assignment → **Contributor** → **Eligible**
4. Select the `grp-*-privileged-admins` group as principal
5. Configure activation requirements (MFA, ticket justification, duration)

## Conditional Access Policies (Portal-Only)

Create policies in Microsoft Entra ID → Security → Conditional Access:
- Require MFA for privileged roles
- Block legacy authentication
- Require compliant device for admin access
- Sign-in risk policy (requires Identity Protection P2)

## Customization

- Add more policy definitions for cost governance, naming conventions
- Create PIM-eligible assignments for specific users
- Add Conditional Access policies via `azuread_conditional_access_policy` resource

## Security Considerations

- DataClassification: Confidential
- Activity logs retained 90 days in Log Analytics
- Policy enforces Environment tag preventing untagged resource sprawl

## Known Gaps

- PIM role eligibility assignments require Microsoft Graph write permissions
- Conditional Access policies not deployed via IaC in this baseline

## Next Steps

- Add `azuread_conditional_access_policy` for MFA enforcement
- Configure PIM access reviews for periodic recertification
- Integrate with Microsoft Sentinel for privileged access analytics
