# Architecture — PIM + Conditional Access

## Design Decisions

- **Just-in-time access** — privileged role is Eligible (not Active) by default; only activated when needed
- **Security groups for RBAC** — manage group membership rather than direct user assignments
- **Azure Policy** — preventive control that complements detective controls (logs, alerts)
- **Activity logs to Log Analytics** — full audit trail for privileged operations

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

## Conditional Access Controls (Portal-Required)

| Policy | Condition | Effect |
|---|---|---|
| Require MFA | All privileged roles | Block if no MFA |
| Block Legacy Auth | Any auth flow | Block |
| Require compliant device | Admin access | Block |
| Sign-in risk | High risk | Require password reset |

## Least Privilege Assignments

| Group | Role | Scope | Type |
|---|---|---|---|
| privileged-admins | Contributor | Resource Group | Eligible (PIM) |
| readonly-users | Reader | Resource Group | Active (permanent) |

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Confidential |
