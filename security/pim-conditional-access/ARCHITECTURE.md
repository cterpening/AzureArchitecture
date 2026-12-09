# Architecture — PIM + Conditional Access

The templates provision the Azure foundations listed in the [README](README.md). The activation flow below describes an optional tenant configuration that requires an authorized PIM rollout.
## Design Decisions

- Terraform supplies two groups and grants Reader to the read-only group. Privileged access requires a separate eligibility assignment.
- An Indexed Azure Policy definition checks the Environment tag on eligible resources inside the starter resource group.
- Terraform can export four subscription activity-log categories to Log Analytics. Tenant sign-in and PIM audit data require separate configuration.

## Zero Trust Access Model

```
User requests elevated access
       │
       ▼
PIM Activation Request
  ├─ Requires: Justification
  ├─ Requires: MFA
  ├─ Optional: Ticket number
  └─ Max duration: configurable (e.g., 4 hours)
       │
       ▼ Approved
Contributor active for limited time
       │ expires
       ▼
Back to Eligible (no standing privilege)
```

## Conditional Access design examples for a separately licensed tenant rollout

| Policy | Condition | Effect |
|---|---|---|
| Require MFA | All privileged roles | Block if no MFA |
| Block Legacy Auth | Any auth flow | Block |
| Require compliant device | Admin access | Block |
| Sign-in risk | High risk | Require password reset |

## Intended role assignments

| Group | Role | Scope | Type |
|---|---|---|---|
| privileged-admins | Contributor | Resource Group | Optional PIM eligibility assigned separately |
| readonly-users | Reader | Resource Group | Permanent Terraform grant |

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Confidential |
